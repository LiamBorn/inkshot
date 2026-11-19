"""Builds code/new/CombatTextScreen.lua from code/received/CombatTextScreen.lua (live 3040823975), 2026-10-11:
the points feed's ink-splat motion (reference/points_feed_motion/PLAN.md). Every anchor must match exactly once."""
import os

HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "received", "CombatTextScreen.lua"), encoding="utf-8").read()


def sub(old: str, new: str) -> None:
    global src
    n = src.count(old)
    assert n == 1, (n, old[:80])
    src = src.replace(old, new)


# ---------------------------------------------------------------- header
sub(
    """	The authored parts are templates; numbers are pooled copies under DamageNumbers (placed in pixels).
	  CombatTextScreen.new(gui)   :SetLocate(fn?)   :OnHit(victimId?, damage, zone?, world?, blocked, killed, now)
	  :OnKill(victimId, victimName, reward, now)   :OnAssist(victimId, reward, now)   :Step(frame)   :Reset()
	  :Inspect()
]]""",
    """	(2026-10-11, user request: animate the "+5p" list frame, plan reference/points_feed_motion/PLAN.md) The feed's
	motion is now an ink splat at 1x (FeedTimeScale), unless PointsFeed's Motion attribute is "Classic" (the
	2026-10-08 motion above, kept as the rollback):
	  in      the number stamps (x1.6 -> 1) and flashes, the splash shoots out to the right from behind it (a
	          UIGradient wipe uncovers it: never squeezed) and lands with one squash, droplets fly off its tip, the
	          name decodes as before, the bonus rows slide in one by one while they decode, the number counts up.
	  combo   a splat while it shows: the line punches, the new name decodes, the number keeps counting (a running
	          total), the old rows slide out bottom first and the new ones slide in; an assist slides "+3p Assisting"
	          in on top and pushes the rows down a slot. The hold restarts at every event.
	  hold    0.9 s after the latest event the splash dims to 60 %.
	  out     FeedSplatHold (2.4 s) after the latest event the rows slide out bottom first, then the text fades
	          and the splash dries (InkSplat.dry).
	  Reduced motion: no slides, stamps, squash or droplets; the exit is a 0.12 s fade.
	  E1: KillRow.Ink (a white splash) + KillRow.Shine are shown, tinted with the victim's ink, when OnKill /
	  OnAssist get an ink colour; otherwise the authored orange Art. E2: frame.Zoomed dims the feed to
	  FeedZoomAlpha. E3: names longer than FeedNameMax letters end in "...". Touch: frame.Device "Touch" moves the
	  feed to its TouchPosition attribute (today's spot; the PC spot would cover the grenade button on phones).
	  Rows are a pool: BonusRow1, BonusRow2 and two runtime copies (FeedRow3/4) placed on BonusRow1/2's slots.
	The authored parts are templates; numbers are pooled copies under DamageNumbers (placed in pixels).
	  CombatTextScreen.new(gui)   :SetLocate(fn?)   :OnHit(victimId?, damage, zone?, world?, blocked, killed, now)
	  :OnKill(victimId, victimName, reward, now, ink?)   :OnAssist(victimId, reward, now, ink?)   :Step(frame)
	  :Reset()   :Inspect()
]]""",
)

sub(
    """local UiFx = require(script.Parent.Parent.Parent.Parent.Parent.UI.UiFx)

export type FrameInfo = { Dt: number, Now: number, Camera: Camera? }""",
    """local UiFx = require(script.Parent.Parent.Parent.Parent.Parent.UI.UiFx)
local InkSplat = require(script.Parent.Parent.Parent.Parent.Parent.UI.InkSplat)

-- (2026-10-11) Device "Touch" = the touch layout (feed at its TouchPosition); Zoomed = the viewer aims (E2)
export type FrameInfo = { Dt: number, Now: number, Camera: Camera?, Device: string?, Zoomed: boolean? }""",
)

# ---------------------------------------------------------------- types
sub(
    """type Feed = {
	Root: GuiObject,""",
    """-- (2026-10-11) one line of the splat motion's list (plan seconds = real seconds / FeedTimeScale)
type SplatRow = {
	Label: string,
	Amount: number,
	EnterAt: number,
	Slot: number, -- 0 = BonusRow1's slot, 1 = BonusRow2's, 2 = below them (pushed out)
	SlotFrom: number,
	MoveAt: number?,
	LeaveAt: number?,
	LeaveFor: number,
	LeaveSlide: number, -- feed widths it slides right while it leaves
	Inst: FeedRow?, -- the pooled row that draws it
}

type Splat = {
	FirstAt: number,
	LastAt: number,
	Running: number, -- every coin since the feed came in
	Seg: { At: number, From: number, To: number, Dur: number }, -- the count running now
	FlashAt: number,
	NumPunchAt: number?,
	LinePunch: { At: number, Peak: number }?,
	Shoot: { At: number, From: number, Squash: boolean },
	Undim: { At: number, From: number }?,
	Headline: { Text: string, At: number, Assist: boolean },
	Ink: Color3?,
	Rows: { SplatRow },
	Bursts: { { At: number, Kind: string, Done: boolean } },
	Exiting: boolean,
	K: number?, -- when the kill line starts to leave
}

type Feed = {
	Root: GuiObject,""",
)

sub(
    """	Name: string,
	Shown: number?, -- the top number currently written
}""",
    """	Name: string,
	Shown: number?, -- the top number currently written
	-- (2026-10-11) the ink-splat motion
	Motion: string, -- "Splat" | "Classic" (this feed's run)
	Home: UDim2, -- PointsFeed's authored position (PC and controller)
	TouchPosition: UDim2?,
	Touch: boolean,
	Zoom: number, -- 1 .. FeedZoomAlpha (E2)
	KillHome: UDim2?,
	KillScale: UIScale?,
	Ink: ImageLabel?,
	Shine: ImageLabel?,
	Images: { ImageLabel }, -- Art, Ink, Shine: drawn alike
	Wipes: { UIGradient },
	TextFaders: { Fader }, -- the kill line's words
	Slots: { { Left: number, Y: number } },
	Pool: { FeedRow },
	Used: { [FeedRow]: boolean },
	Splat: Splat?,
}""",
)

sub(
    """	_kills: number,
	_assists: number,
}""",
    """	_kills: number,
	_assists: number,
	_spray: InkSplat.Spray?, -- (2026-10-11) the feed's droplets, on a layer made at the first spray
}""",
)

# ---------------------------------------------------------------- constants
sub(
    """local FLASH_TIME = 0.18
""",
    """local FLASH_TIME = 0.18
-- (2026-10-11, reference/points_feed_motion/PLAN.md) the ink-splat motion; times are plan seconds at 1x
CombatTextScreen.FeedMotion = "Splat" -- PointsFeed's Motion attribute wins; "Classic" = the 2026-10-08 motion
CombatTextScreen.FeedTimeScale = 1 -- 4 = the 1/4 speed of the death screen and respawn wipe
CombatTextScreen.FeedSplatHold = 2.4 -- s after the latest event before it leaves
CombatTextScreen.FeedDimAt = 0.9 -- s after the latest event the splash dims ...
CombatTextScreen.FeedDimFor = 0.3
CombatTextScreen.FeedDim = 0.6 -- ... to this strength
CombatTextScreen.FeedComboCount = 0.45 -- s a combo's count takes
CombatTextScreen.FeedNameMax = 16 -- letters of a name before it ends in "..." (E3)
CombatTextScreen.FeedZoomAlpha = 0.35 -- the feed's strength while the viewer aims (E2)
CombatTextScreen.FeedDroplets = 6 -- off a first splash (High graphics; InkSplat.dropletCount)
local LABEL_DELAY = 0.02
local SHOOT = 0.14 -- the splash's wipe
local ROW_IN, ROW_FADE, ROW_SLIDE = 0.16, 0.06, 18 / 478 -- slide (feed widths: 18 design px of the 1x feed)
local ROW_PUSH = 0.18 -- a row moving down a slot
local OUT_GAP, OUT_ROW, OUT_SLIDE = 0.04, 0.14, 16 / 478
local COMBO_GAP, COMBO_OUT, COMBO_SLIDE = 0.03, 0.12, 14 / 478
local TEXT_OUT, DRY_DELAY = 0.08, 0.02
local REDUCED_OUT = 0.12
local SETTLED = 0.86 -- the count's punch and the droplets are over
local ZOOM_RATE = 1 / 0.12
local ART_INK = Color3.fromRGB(255, 138, 20) -- the authored splash's orange (droplets without a victim ink)
local STAMP = InkSplat.Presets.Stamp
""",
)

# ---------------------------------------------------------------- construction
sub(
    """			Name = "",
			Shown = nil,
		}
		feedRoot.Visible = false
	end
	return self
end""",
    """			Name = "",
			Shown = nil,
			Motion = CombatTextScreen.FeedMotion,
			Home = feedRoot.Position,
			TouchPosition = nil,
			Touch = false,
			Zoom = 1,
			KillHome = if killRow ~= nil then killRow.Position else nil,
			KillScale = if killRow ~= nil then Ui.scaleOf(killRow, "FeedPunch") else nil,
			Ink = nil,
			Shine = nil,
			Images = {},
			Wipes = {},
			TextFaders = if line ~= nil then fadersOf(line) else {},
			Slots = {},
			Pool = {},
			Used = {},
			Splat = nil,
		}
		local feed = self._feed :: Feed
		local touch = feedRoot:GetAttribute("TouchPosition")
		feed.TouchPosition = if typeof(touch) == "UDim2" then touch else nil
		-- (2026-10-11) the splash pictures: the authored Art, and (E1) the white Ink + its Shine when the template has them
		local ink, shine = Ui.gui(killRow, "Ink"), Ui.gui(killRow, "Shine")
		feed.Ink = if ink ~= nil and ink:IsA("ImageLabel") then ink else nil
		feed.Shine = if shine ~= nil and shine:IsA("ImageLabel") then shine else nil
		for _, image in { art, feed.Ink, feed.Shine } do
			if image ~= nil and image:IsA("ImageLabel") then
				table.insert(feed.Images, image)
				local wipe = image:FindFirstChild("FeedWipe")
				if wipe == nil or not wipe:IsA("UIGradient") then
					local made = Instance.new("UIGradient")
					made.Name = "FeedWipe"
					made.Archivable = false
					made.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0),
						NumberSequenceKeypoint.new(0.497, 0),
						NumberSequenceKeypoint.new(0.503, 1),
						NumberSequenceKeypoint.new(1, 1),
					})
					made.Parent = image
					wipe = made
				end
				(wipe :: UIGradient).Enabled = false
				table.insert(feed.Wipes, wipe :: UIGradient)
			end
		end
		if feed.Ink ~= nil then
			(feed.Ink :: ImageLabel).Visible = false
		end
		if feed.Shine ~= nil then
			(feed.Shine :: ImageLabel).Visible = false
		end
		-- the list's slots (BonusRow1 / BonusRow2: left edge + centre height) and its pool of four rows
		for index = 1, 2 do
			local row = bonus[index]
			if row ~= nil then
				local r = row.Row
				table.insert(feed.Slots, { Left = r.Position.X.Scale - r.Size.X.Scale / 2, Y = r.Position.Y.Scale })
				table.insert(feed.Pool, row)
			end
		end
		local first = bonus[1]
		if first ~= nil then
			for index = #feed.Pool + 1, 4 do
				local copy = first.Row:Clone()
				copy.Name = "FeedRow" .. index
				copy.Archivable = false
				copy:SetAttribute("MaxRight", nil)
				copy.Visible = false
				copy.Parent = feedRoot
				local row = feedRow(copy)
				if row ~= nil then
					table.insert(feed.Pool, row)
				end
			end
		end
		feedRoot.Visible = false
	end
	return self
end""",
)

# ---------------------------------------------------------------- the splat motion (inserted before the Classic OnKill)
SPLAT = r'''
------------------------------------------------------------------------------------------------
-- Points feed: the ink-splat motion (2026-10-11)
------------------------------------------------------------------------------------------------

local function timeScale(): number
	local scale = CombatTextScreen.FeedTimeScale
	return if type(scale) == "number" and scale > 0 then scale else 1
end

-- InkSplat's curves run at the kit's TimeScale: plan seconds -> its clock (the feed plays at 1x)
local function kit(planSeconds: number): number
	return planSeconds * InkSplat.TimeScale
end

local function outCubic(u: number): number
	local v = 1 - math.clamp(u, 0, 1)
	return 1 - v * v * v
end

local function outQuart(u: number): number
	local v = 1 - math.clamp(u, 0, 1)
	return 1 - v * v * v * v
end

local function inQuad(u: number): number
	local v = math.clamp(u, 0, 1)
	return v * v
end

local function outQuad(u: number): number
	local v = 1 - math.clamp(u, 0, 1)
	return 1 - v * v
end

local function motionOf(feed: Feed): string
	local motion = feed.Root:GetAttribute("Motion")
	return if motion == "Classic" then "Classic" else CombatTextScreen.FeedMotion
end

-- (E3) a name longer than FeedNameMax letters ends in "..."
function CombatTextScreen.cutName(name: string): string
	local list = graphemesOf(name)
	local max = CombatTextScreen.FeedNameMax
	if #list <= max then
		return name
	end
	return table.concat(list, "", 1, max) .. "\u{2026}"
end

local function segValue(splat: Splat, t: number): number
	local seg = splat.Seg
	local u = if seg.Dur > 0 then (t - seg.At) / seg.Dur else 1
	return math.floor(seg.From + (seg.To - seg.From) * outQuad(u) + 0.5)
end

-- the splash's strength: full, then dimmed after FeedDimAt; a new event brings it back over 0.08 s
local function dimOf(splat: Splat, t: number): number
	local tau = t - splat.LastAt
	local base = if tau < CombatTextScreen.FeedDimAt
		then 1
		else 1 + (CombatTextScreen.FeedDim - 1) * outCubic((tau - CombatTextScreen.FeedDimAt) / CombatTextScreen.FeedDimFor)
	local undim = splat.Undim
	if undim ~= nil and t >= undim.At and t < undim.At + 0.08 then
		base = undim.From + (1 - undim.From) * ((t - undim.At) / 0.08)
	end
	return base
end

local function rowSlot(row: SplatRow, t: number): number
	local at = row.MoveAt
	if at == nil then
		return row.Slot
	end
	if t < at then
		return row.SlotFrom
	end
	return row.SlotFrom + (row.Slot - row.SlotFrom) * outCubic((t - at) / ROW_PUSH)
end

-- a slot's left edge and centre height (feed scale); past slot 1 the step repeats (a row pushed out)
local function slotAt(feed: Feed, slot: number): (number, number)
	local a = feed.Slots[1]
	local b = feed.Slots[2] or a
	if a == nil then
		return 0, 0.5
	end
	if slot <= 1 then
		local u = math.max(0, slot)
		return a.Left + (b.Left - a.Left) * u, a.Y + (b.Y - a.Y) * u
	end
	return b.Left, b.Y + (slot - 1) * (b.Y - a.Y)
end

local function releaseRow(feed: Feed, row: SplatRow)
	local inst = row.Inst
	if inst ~= nil then
		feed.Used[inst] = nil
		inst.Row.Visible = false
		row.Inst = nil
	end
end

local function releaseAll(feed: Feed)
	local splat = feed.Splat
	if splat ~= nil then
		for _, row in splat.Rows do
			releaseRow(feed, row)
		end
		table.clear(splat.Rows)
	end
	for _, inst in feed.Pool do
		feed.Used[inst] = nil
		inst.Row.Visible = false
	end
end

-- a free pooled row (the slot's own template row first); when all four are busy, the oldest leaving row's
local function takeRow(feed: Feed, splat: Splat, slot: number): FeedRow?
	local own = feed.Pool[slot + 1]
	if own ~= nil and not feed.Used[own] then
		return own
	end
	for _, inst in feed.Pool do
		if not feed.Used[inst] then
			return inst
		end
	end
	for _, row in splat.Rows do
		if row.LeaveAt ~= nil and row.Inst ~= nil then
			local inst = row.Inst :: FeedRow
			releaseRow(feed, row)
			return inst
		end
	end
	return nil
end

local function addRow(feed: Feed, splat: Splat, label: string, amount: number, enterAt: number, slot: number)
	local row: SplatRow = {
		Label = label,
		Amount = amount,
		EnterAt = enterAt,
		Slot = slot,
		SlotFrom = slot,
		MoveAt = nil,
		LeaveAt = nil,
		LeaveFor = OUT_ROW,
		LeaveSlide = OUT_SLIDE,
		Inst = nil,
	}
	local inst = takeRow(feed, splat, slot)
	if inst ~= nil then
		feed.Used[inst] = true
		row.Inst = inst
		Ui.setText(inst.Points, pointsText(amount))
		fitLabel(inst, label)
		fade(inst.Faders, 1)
		local scale = Ui.scaleOf(inst.Points :: Instance, "HudPop")
		scale.Scale = 1
		inst.Row.Visible = true
	end
	table.insert(splat.Rows, row)
end

local function leave(row: SplatRow, at: number, seconds: number, slide: number)
	row.LeaveAt = at
	row.LeaveFor = seconds
	row.LeaveSlide = slide
end

-- live rows (not leaving), bottom first
local function liveRows(splat: Splat): { SplatRow }
	local list: { SplatRow } = {}
	for _, row in splat.Rows do
		if row.LeaveAt == nil then
			table.insert(list, row)
		end
	end
	table.sort(list, function(a: SplatRow, b: SplatRow): boolean
		return a.Slot > b.Slot
	end)
	return list
end

local function setHeadline(feed: Feed, splat: Splat, text: string, at: number, assist: boolean)
	splat.Headline = { Text = text, At = at, Assist = assist }
	local kill = feed.Kill
	if kill ~= nil then
		local grow = fitLabel(kill, text)
		local home = feed.ArtHome
		if home ~= nil then
			feed.ArtWidth = home.Size.X.Scale + math.max(0, grow) * feed.LineWidth
		end
	end
end

-- (E1) the victim's ink on the white splash; without one, the authored orange Art
local function setInk(feed: Feed, ink: Color3?)
	local tinted = ink ~= nil and feed.Ink ~= nil
	if feed.Art ~= nil then
		(feed.Art :: GuiObject).Visible = not tinted
	end
	if feed.Ink ~= nil then
		local image = feed.Ink :: ImageLabel
		image.Visible = tinted
		if ink ~= nil then
			image.ImageColor3 = ink
		end
	end
	if feed.Shine ~= nil then
		(feed.Shine :: ImageLabel).Visible = tinted
	end
end

-- puts back what the splat motion moved (before a Classic run)
local function resetSplatLook(feed: Feed)
	releaseAll(feed)
	feed.Splat = nil
	if feed.KillScale ~= nil then
		(feed.KillScale :: UIScale).Scale = 1
	end
	if feed.Kill ~= nil and feed.KillHome ~= nil then
		feed.Kill.Row.Position = feed.KillHome :: UDim2
	end
	for _, wipe in feed.Wipes do
		wipe.Enabled = false
	end
	setInk(feed, nil)
	local home = feed.ArtHome
	for _, image in feed.Images do
		image.ImageTransparency = 0
		if home ~= nil then
			image.Size = home.Size
			image.Position = home.Position
		end
	end
	for index, inst in feed.Pool do
		if index > 2 then
			inst.Row.Visible = false
		end
	end
end

local function bonusLines(reward: KillRewards.Reward): { { Label: string, Amount: number } }
	local list = {}
	for index, line in reward.Lines do
		if index > 1 then
			table.insert(list, { Label = line.Label, Amount = line.Amount })
		end
	end
	return list
end

local function splatEvent(
	feed: Feed,
	assist: boolean,
	headline: string,
	from: number,
	total: number,
	lines: { { Label: string, Amount: number } },
	now: number,
	ink: Color3?
)
	local t = now / timeScale()
	local splat = feed.Splat
	local kill = feed.Kill
	if splat == nil or not feed.Active or t >= splat.LastAt + CombatTextScreen.FeedSplatHold then
		-- a fresh feed
		releaseAll(feed)
		local fresh: Splat = {
			FirstAt = t,
			LastAt = t,
			Running = total,
			Seg = { At = t + 0.04, From = from, To = total, Dur = CombatTextScreen.FeedCount },
			FlashAt = t,
			NumPunchAt = if total > from then t + 0.04 + CombatTextScreen.FeedCount else nil,
			LinePunch = nil,
			Shoot = { At = t, From = 0, Squash = true },
			Undim = nil,
			Headline = { Text = headline, At = t + LABEL_DELAY, Assist = assist },
			Ink = ink,
			Rows = {},
			Bursts = { { At = t + 0.1, Kind = "Enter", Done = false } },
			Exiting = false,
			K = nil,
		}
		feed.Splat = fresh
		setHeadline(feed, fresh, headline, t + LABEL_DELAY, assist)
		setInk(feed, ink)
		if kill ~= nil then
			Ui.setText(kill.Points, pointsText(from))
			fade(feed.TextFaders, 1)
		end
		feed.Shown = from
		for index, line in lines do
			addRow(feed, fresh, line.Label, line.Amount, t + CombatTextScreen.FeedRowStart + CombatTextScreen.FeedRowGap * (index - 1), index - 1)
		end
		feed.Total = total
		feed.Active = true
		feed.Root.Visible = true
		return
	end
	-- a combo: the feed keeps going
	local shown = segValue(splat, t)
	splat.Undim = { At = t, From = dimOf(splat, t) }
	splat.Running += total
	splat.LastAt = t
	splat.FlashAt = t
	splat.Seg = { At = t, From = shown, To = splat.Running, Dur = CombatTextScreen.FeedComboCount }
	splat.NumPunchAt = t + CombatTextScreen.FeedComboCount
	if not assist then
		setHeadline(feed, splat, headline, t, false)
		splat.LinePunch = { At = t, Peak = 1.1 }
		splat.Shoot = { At = t, From = 0.7, Squash = false }
		table.insert(splat.Bursts, { At = t + 0.06, Kind = "Combo", Done = false })
		splat.Ink = ink or splat.Ink
		setInk(feed, splat.Ink)
		for rank, row in liveRows(splat) do
			if row.EnterAt > t then
				releaseRow(feed, row)
				leave(row, t, 0, 0)
			else
				leave(row, t + COMBO_GAP * (rank - 1), COMBO_OUT, COMBO_SLIDE)
			end
		end
		for index, line in lines do
			addRow(feed, splat, line.Label, line.Amount, t + CombatTextScreen.FeedRowStart + CombatTextScreen.FeedRowGap * (index - 1), index - 1)
		end
	else
		splat.LinePunch = { At = t, Peak = 1.05 }
		if not splat.Headline.Assist then
			-- "+3p Assisting" slides in on top; the rows under it move down a slot (past the second: out)
			for _, row in liveRows(splat) do
				row.SlotFrom = rowSlot(row, t)
				row.Slot += 1
				row.MoveAt = t
				if row.Slot >= 2 then
					leave(row, t, OUT_ROW, OUT_SLIDE)
				end
			end
			addRow(feed, splat, KillRewards.Labels.Assist, total, t + 0.02, 0)
		end
	end
	feed.Total = splat.Running
end

local function launch(self: CombatTextScreen, feed: Feed, splat: Splat, kind: string, t: number)
	if UiFx.IsReducedMotion() then
		return
	end
	local image = if feed.Ink ~= nil and (feed.Ink :: ImageLabel).Visible then feed.Ink else feed.Art
	if image == nil then
		return
	end
	local spray = self._spray
	if spray == nil then
		local layer = InkSplat.layer(self._root, "FeedDrops", feed.Root.ZIndex + 1)
		spray = InkSplat.Spray.new(layer)
		self._spray = spray
	end
	local layer = self._root:FindFirstChild("FeedDrops") :: GuiObject?
	if layer == nil then
		return
	end
	local origin = (layer :: GuiObject).AbsolutePosition
	local position, size = (image :: GuiObject).AbsolutePosition, (image :: GuiObject).AbsoluteSize
	local pixel = math.max(self._root.AbsoluteSize.Y, 1) / 1080
	local color = splat.Ink or ART_INK
	local centreY = position.Y + size.Y / 2 - origin.Y
	local tip = Vector2.new(position.X + size.X * 0.985 - origin.X, centreY)
	local radius = 34 * pixel
	local clock = kit(t)
	local count = if kind == "Enter" then CombatTextScreen.FeedDroplets else 3;
	(spray :: InkSplat.Spray):Launch(clock, tip, radius, color, {
		Count = if kind == "Enter" then math.max(1, count - 2) else count,
		Direction = 0,
		Arc = math.rad(110),
		Start = 0,
		Distance = { 0.35, 1 },
		Size = { 6, 10 },
	})
	if kind == "Enter" then
		local tail = Vector2.new(position.X + 26 * pixel - origin.X, centreY);
		(spray :: InkSplat.Spray):Launch(clock, tail, radius, color, {
			Count = 2,
			Direction = math.pi,
			Arc = math.rad(70),
			Start = 0,
			Distance = { 0.35, 0.9 },
			Size = { 6, 9 },
		})
	end
end

local function hideSplat(feed: Feed)
	releaseAll(feed)
	feed.Splat = nil
	feed.Active = false
	feed.Root.Visible = false
end

local function stepSplat(self: CombatTextScreen, feed: Feed, now: number)
	local splat = feed.Splat
	if not feed.Active or splat == nil then
		return
	end
	local s = splat :: Splat
	local t = now / timeScale()
	local reduced = UiFx.IsReducedMotion()
	local exitStart = s.LastAt + CombatTextScreen.FeedSplatHold
	if t >= exitStart and not s.Exiting then
		s.Exiting = true
		local live = liveRows(s)
		for rank, row in live do
			leave(row, exitStart + OUT_GAP * (rank - 1), OUT_ROW, OUT_SLIDE)
		end
		s.K = exitStart + OUT_GAP * #live
	end
	local k = s.K or math.huge
	local endAt = if reduced then exitStart + REDUCED_OUT else k + DRY_DELAY + InkSplat.dryEnd() / InkSplat.TimeScale
	if t >= endAt then
		hideSplat(feed)
		return
	end
	-- the feed's strength: E2's zoom dim, and reduced motion's fade out
	local m = feed.Zoom
	if reduced and t >= exitStart then
		m *= 1 - math.clamp((t - exitStart) / REDUCED_OUT, 0, 1)
	end
	local kill = feed.Kill
	-- the kill line's words
	local textIn = if reduced then 1 else math.clamp((t - s.FirstAt) / 0.04, 0, 1)
	local textOut = if reduced or t < k then 0 else math.clamp((t - k) / TEXT_OUT, 0, 1)
	local textAlpha = math.min(textIn, 1 - textOut) * m
	fade(feed.TextFaders, 1 - textAlpha)
	if kill ~= nil then
		local value = if reduced then s.Seg.To else segValue(s, t)
		if value ~= feed.Shown then
			feed.Shown = value
			Ui.setText(kill.Points, pointsText(value))
		end
		local points = kill.Points
		if kill.PointsColor ~= nil then
			local flash = if reduced then 1 else math.clamp((t - s.FlashAt) / FLASH_TIME, 0, 1)
			Ui.setTextColor(points, if flash >= 1 then kill.PointsColor :: Color3 else FLASH_COLOR:Lerp(kill.PointsColor :: Color3, flash))
		end
		if points ~= nil and points:IsA("GuiObject") then
			local scale = 1
			if not reduced then
				scale = InkSplat.land(kit(t - s.FirstAt), STAMP).Scale
				if s.NumPunchAt ~= nil then
					scale *= InkSplat.punch(kit(t - (s.NumPunchAt :: number)), 1.12)
				end
			end
			Ui.scaleOf(points, "HudPop").Scale = scale
		end
		local u = if reduced then 1 else math.clamp((t - s.Headline.At) / CombatTextScreen.FeedReveal, 0, 1)
		drawLabel(kill, if u >= 1 then math.huge else math.floor(#kill.Graphemes * u), math.floor(math.max(0, t - s.Headline.At) * 30))
		-- the line punches around its number end
		local punch = 1
		local linePunch = s.LinePunch
		if linePunch ~= nil and not reduced then
			punch = InkSplat.punch(kit(t - linePunch.At), linePunch.Peak)
		end
		if feed.KillScale ~= nil and feed.KillHome ~= nil then
			(feed.KillScale :: UIScale).Scale = punch
			local home = feed.KillHome :: UDim2
			local shift = (punch - 1) * kill.Row.Size.X.Scale / 2
			kill.Row.Position = UDim2.new(home.X.Scale + shift, home.X.Offset, home.Y.Scale, home.Y.Offset)
		end
	end
	-- the splash: uncovered left to right, one squash on landing, dimmed while it holds, dried at the exit
	local home = feed.ArtHome
	if home ~= nil then
		local shoot = s.Shoot
		local reveal = if reduced then 1 else shoot.From + (1 - shoot.From) * outQuart((t - shoot.At) / SHOOT)
		local sx, sy = 1, 1
		if shoot.Squash and not reduced then
			local ts = t - shoot.At
			sy = if ts < 0.09 then 0.55 + (1.08 - 0.55) * outQuart(ts / 0.09) else 1.08 + (1 - 1.08) * outCubic((ts - 0.09) / 0.15)
			sx = if ts < SHOOT then 1 + 0.04 * outQuart(ts / SHOOT) else 1.04 - 0.04 * outCubic((ts - SHOOT) / 0.1)
		end
		local dryScale, dryAlpha = 1, 1
		if not reduced and t >= k + DRY_DELAY then
			local pose = InkSplat.dry(kit(t - k - DRY_DELAY))
			dryScale, dryAlpha = pose.Scale, pose.Alpha
		end
		local alpha = textIn * dimOf(s, t) * dryAlpha * m
		local left = home.Position.X.Scale - home.Size.X.Scale / 2
		local width = feed.ArtWidth * sx * dryScale
		local size = UDim2.new(width, 0, home.Size.Y.Scale * sy * dryScale, home.Size.Y.Offset)
		local position = UDim2.new(left + width / 2, 0, home.Position.Y.Scale, home.Position.Y.Offset)
		for _, image in feed.Images do
			image.Size = size
			image.Position = position
			image.ImageTransparency = 1 - alpha
		end
		for _, wipe in feed.Wipes do
			wipe.Enabled = reveal < 1
			if reveal < 1 then
				wipe.Offset = Vector2.new(math.clamp(reveal, 0, 1) - 0.5, 0)
			end
		end
	end
	-- the list: rows slide in while they decode, move down a slot, slide out
	for index = #s.Rows, 1, -1 do
		local row = s.Rows[index]
		local inst = row.Inst
		if row.LeaveAt ~= nil and t >= (row.LeaveAt :: number) + row.LeaveFor then
			releaseRow(feed, row)
			table.remove(s.Rows, index)
			continue
		end
		if inst == nil then
			continue
		end
		local r = inst :: FeedRow
		if t < row.EnterAt and not reduced then
			fade(r.Faders, 1)
			continue
		end
		local ti = math.max(0, t - row.EnterAt)
		local lu = if row.LeaveAt ~= nil and t >= (row.LeaveAt :: number) then inQuad((t - (row.LeaveAt :: number)) / math.max(row.LeaveFor, 1e-3)) else 0
		local slideIn = if reduced then 0 else -ROW_SLIDE * (1 - outCubic(ti / ROW_IN))
		local alphaIn = if reduced then 1 else math.clamp(ti / ROW_FADE, 0, 1)
		local slotLeft, slotY = slotAt(feed, if reduced then row.Slot else rowSlot(row, t))
		local x = slotLeft + r.Row.Size.X.Scale / 2 + slideIn + (if reduced then 0 else row.LeaveSlide * lu)
		r.Row.Position = UDim2.new(x, 0, slotY, 0)
		local alpha = alphaIn * (1 - lu) * m
		if reduced then
			-- rows a combo replaced go at once; at the exit they fade with the line (m)
			alpha = if row.LeaveAt ~= nil and (row.LeaveAt :: number) < exitStart then 0 else m
		end
		fade(r.Faders, 1 - alpha)
		local u = if reduced then 1 else math.clamp(ti / CombatTextScreen.FeedRowReveal, 0, 1)
		drawLabel(r, if u >= 1 then math.huge else math.floor(#r.Graphemes * u), math.floor(ti * 30))
		local points = r.Points
		if points ~= nil and points:IsA("GuiObject") then
			Ui.scaleOf(points, "HudPop").Scale = if reduced then 1 else InkSplat.land(kit(ti), STAMP, 1, 1.45).Scale
		end
	end
	-- droplets off the splash
	for _, burst in s.Bursts do
		if not burst.Done and t >= burst.At then
			burst.Done = true
			launch(self, feed, s, burst.Kind, t)
		end
	end
end

-- where the feed sits (touch layout) and how strong it is (E2: while the viewer aims)
local function stepLayout(feed: Feed, frame: FrameInfo)
	local touch = frame.Device == "Touch" and feed.TouchPosition ~= nil
	if touch ~= feed.Touch then
		feed.Touch = touch
		feed.Root.Position = if touch then feed.TouchPosition :: UDim2 else feed.Home
	end
	local target = if frame.Zoomed == true then CombatTextScreen.FeedZoomAlpha else 1
	local dt = if type(frame.Dt) == "number" and frame.Dt > 0 then frame.Dt else 1 / 60
	if UiFx.IsReducedMotion() then
		feed.Zoom = target
	elseif feed.Zoom < target then
		feed.Zoom = math.min(target, feed.Zoom + dt * ZOOM_RATE)
	elseif feed.Zoom > target then
		feed.Zoom = math.max(target, feed.Zoom - dt * ZOOM_RATE)
	end
end

local function splatPhase(feed: Feed): string
	local splat = feed.Splat
	if not feed.Active or splat == nil then
		return "Hidden"
	end
	return "Shown"
end

'''

sub(
    """--[[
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
""",
    SPLAT
    + """--[[
	The viewer splatted `victimName`: the feed shows what the splat earns (KillRewards.forSplat). A second report
	of the same splat (CombatFeedback.Killed, then CombatantEliminated) within 0.6 s is ignored. (2026-10-11) `ink` =
	the victim's ink (E1: the splash in it); the splat motion keeps a showing feed going (combo).
]]
function CombatTextScreen.OnKill(self: CombatTextScreen, victimId: number, victimName: string, reward: KillRewards.Reward, now: number, ink: Color3?)
	local feed = self._feed
	self._now = now
	if feed == nil then
		return
	end
	if feed.Active and feed.VictimId == victimId and now - feed.StartedAt < 0.6 then
		return
	end
	self._kills += 1
	if not feed.Active then
		feed.Motion = motionOf(feed)
	end
	if feed.Motion ~= "Classic" then
		feed.VictimId = victimId
		feed.Name = victimName
		feed.StartedAt = now
		feed.From = reward.Splat
		splatEvent(feed, false, KillRewards.Labels.Splat .. " " .. CombatTextScreen.cutName(victimName), reward.Splat, reward.Total, bonusLines(reward), now, ink)
		return
	end
	resetSplatLook(feed)
""",
)

sub(
    """function CombatTextScreen.OnAssist(self: CombatTextScreen, victimId: number, reward: KillRewards.AssistReward, now: number)
	local feed = self._feed
	self._now = now
	if feed == nil then
		return
	end
	if feed.Active and feed.VictimId == victimId and now - feed.StartedAt < 0.6 then
		return
	end
	self._assists += 1
""",
    """function CombatTextScreen.OnAssist(self: CombatTextScreen, victimId: number, reward: KillRewards.AssistReward, now: number, ink: Color3?)
	local feed = self._feed
	self._now = now
	if feed == nil then
		return
	end
	if feed.Active and feed.VictimId == victimId and now - feed.StartedAt < 0.6 then
		return
	end
	self._assists += 1
	if not feed.Active then
		feed.Motion = motionOf(feed)
	end
	if feed.Motion ~= "Classic" then
		feed.VictimId = victimId
		feed.StartedAt = now
		feed.From = reward.Total
		splatEvent(feed, true, KillRewards.Labels.Assist, reward.Total, reward.Total, {}, now, ink)
		return
	end
	resetSplatLook(feed)
""",
)

# ---------------------------------------------------------------- frame loop
sub(
    """	local feed = self._feed
	if feed ~= nil then
		stepFeed(self, feed, now)
	end
end""",
    """	local feed = self._feed
	if feed ~= nil then
		stepLayout(feed, frame)
		if feed.Motion == "Classic" then
			stepFeed(self, feed, now)
		else
			stepSplat(self, feed, now)
		end
	end
	local spray = self._spray
	if spray ~= nil then
		spray:Step(kit(now / timeScale()))
	end
end""",
)

sub(
    """	local feed = self._feed
	if feed ~= nil then
		feed.Active = false
		feed.Root.Visible = false
	end
end""",
    """	local feed = self._feed
	if feed ~= nil then
		releaseAll(feed)
		feed.Splat = nil
		feed.Active = false
		feed.Root.Visible = false
	end
	local spray = self._spray
	if spray ~= nil then
		spray:Clear()
	end
end""",
)

sub(
    """	local feed = self._feed
	local bonus: { string } = {}
	if feed ~= nil then
		for _, row in feed.Bonus do
			if row.Row.Visible then
				table.insert(bonus, Ui.getText(row.Points) .. " " .. row.Text)
			end
		end
	end""",
    """	local feed = self._feed
	local bonus: { string } = {}
	local splat = if feed ~= nil then feed.Splat else nil
	if feed ~= nil and feed.Motion ~= "Classic" then
		-- (2026-10-11) the list's live rows, top slot first
		if splat ~= nil then
			local live = liveRows(splat)
			for index = #live, 1, -1 do
				local row = live[index]
				table.insert(bonus, pointsText(row.Amount) .. " " .. row.Label)
			end
		end
	elseif feed ~= nil then
		for _, row in feed.Bonus do
			if row.Row.Visible then
				table.insert(bonus, Ui.getText(row.Points) .. " " .. row.Text)
			end
		end
	end
	local now = self._now / timeScale()
	local phase = "Hidden"
	if feed ~= nil and feed.Active then
		if feed.Motion == "Classic" or splat == nil then
			phase = "Classic"
		else
			local s = splat :: Splat
			phase = if now < s.LastAt + SETTLED then (if s.LastAt == s.FirstAt then "In" else "Combo")
				elseif now < s.LastAt + CombatTextScreen.FeedSplatHold then "Hold"
				else "Out"
		end
	end""",
)

sub(
    """		FeedBonus = bonus,
		FeedTotal = if feed ~= nil then feed.Total else nil,
	}""",
    """		FeedBonus = bonus,
		FeedTotal = if feed ~= nil then feed.Total else nil,
		-- (2026-10-11) the splat motion
		FeedMotion = if feed ~= nil then feed.Motion else nil,
		FeedPhase = phase,
		FeedRunning = if splat ~= nil then splat.Running else nil,
		FeedDim = if splat ~= nil then dimOf(splat, now) else nil,
		FeedInk = if splat ~= nil and splat.Ink ~= nil then (splat.Ink :: Color3):ToHex() else nil,
		FeedTinted = feed ~= nil and feed.Ink ~= nil and (feed.Ink :: ImageLabel).Visible,
		FeedTouch = feed ~= nil and feed.Touch,
		FeedZoom = if feed ~= nil then feed.Zoom else nil,
		FeedDroplets = if self._spray ~= nil then (self._spray :: InkSplat.Spray):Count() else 0,
	}""",
)

os.makedirs(os.path.join(HERE, "new"), exist_ok=True)
open(os.path.join(HERE, "new", "CombatTextScreen.lua"), "w", encoding="utf-8", newline="").write(src)
print("new/CombatTextScreen.lua", len(src), "bytes")
