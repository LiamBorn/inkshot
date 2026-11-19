#!/usr/bin/env python3
"""Exact-text edits: received/GameplayScreen.lua -> new/GameplayScreen.lua (kill feed pills on springs, 2026-10-08)."""
import re
import sys

src_path, dst_path = sys.argv[1], sys.argv[2]
s = open(src_path).read()


def sub(old, new):
    global s
    n = s.count(old)
    if n != 1:
        sys.exit(f"expected 1 match, found {n}: {old[:90]!r}")
    s = s.replace(old, new)


def after_line(pattern, text):
    """Insert `text` after the single line matching regex `pattern`."""
    global s
    found = list(re.finditer(pattern, s, re.M))
    if len(found) != 1:
        sys.exit(f"expected 1 line for {pattern!r}, found {len(found)}")
    end = s.index("\n", found[0].end()) + 1
    s = s[:end] + text + s[end:]


# constants (after FEED_SLIDE's line)
after_line(r"^local FEED_SLIDE = 0\.25.*$", """-- (2026-10-08, user request: "Make the kill feed pills slide in smoother") The pills move on critically damped
-- springs, stepped every frame (no TweenService restarts): a new pill glides in from past the screen's edge starting
-- from rest and settles without a bounce, the others glide down a slot keeping their speed when another kill comes
-- in mid-move, and a pill that leaves eases out to the right, then speeds off the screen.
local FEED_SPRING = 14 -- 1/s: the springs' rate (a new pill settles in about 0.45 s)
local FEED_ENTER_FROM = 1.1 -- feed widths right of its place: past the screen's edge
local FEED_EXIT_TO = 1.6 -- a leaving pill heads here (feed widths) ...
local FEED_EXIT_HIDE = 1.1 -- ... and is hidden once past the screen's edge
""")

# FeedRow type: the spring state (after the FitSize field of the type)
after_line(r"^\tFitSize: Vector2,.*$", """\t-- (2026-10-08) the slide springs: SlideX = feed widths right of its place, SlideY = its Position.Y.Scale
\tSlideX: number,
\tSlideVX: number,
\tSlideY: number,
\tSlideVY: number,
\tTargetY: number,
\tLeaving: boolean, -- sliding out to the right (hidden past the screen's edge)
""")

# buildFeedRow: initial spring state
sub("""		FitSize = Vector2.zero,
	}
end""", """		FitSize = Vector2.zero,
		SlideX = 0,
		SlideVX = 0,
		SlideY = frame.Position.Y.Scale,
		SlideVY = 0,
		TargetY = frame.Position.Y.Scale,
		Leaving = false,
	}
end""")

# pure spring + placement, before _layoutFeed
sub("""function GameplayScreen._layoutFeed(self: GameplayScreen, animate: boolean)
	local items = self._feed:GetItems()
	local count = #items
	local used: { [FeedRow]: boolean } = {}
	for order = count, 1, -1 do
		local item = items[order]
		local slot = count - order -- 0 = newest on top
		local target = self._rowHome + UDim2.fromScale(0, slot * self._rowStep)
		local row = rowFor(self, item.Id)
		if row == nil then
			for _, candidate in self._rows do
				if candidate.ItemId == nil and not used[candidate] then
					row = candidate
					break
				end
			end
			if row == nil then
				continue
			end
			local fresh = row :: FeedRow
			fresh.ItemId = item.Id
			drawRow(self, fresh, item)
			fresh.Frame.Visible = true
			if animate and not UiFx.IsReducedMotion() then
				fresh.Frame.Position = target + UDim2.fromScale(1.1, 0)
				tween(fresh.Frame, FEED_SLIDE, { Position = target }, Enum.EasingStyle.Quint)
			else
				fresh.Frame.Position = target
			end
		elseif (row :: FeedRow).Frame.Position ~= target then
			tween((row :: FeedRow).Frame, FEED_SLIDE, { Position = target }, Enum.EasingStyle.Quint)
		end
		used[row :: FeedRow] = true
	end
	for _, row in self._rows do
		if not used[row] and row.ItemId ~= nil then
			row.ItemId = nil
			local frame = row.Frame
			if UiFx.IsReducedMotion() then
				frame.Visible = false
			else
				local out = frame.Position + UDim2.fromScale(1.2, 0)
				local info = TweenInfo.new(FEED_SLIDE, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				local slide = TweenService:Create(frame, info, { Position = out })
				slide.Completed:Once(function()
					if row.ItemId == nil then
						frame.Visible = false
					end
				end)
				slide:Play()
			end
		end
	end
end""", """-- (2026-10-08) One step of a critically damped spring toward `target`: exact for any dt (no overshoot, the velocity
-- carries over when the target changes). Returns the new value and velocity.
function GameplayScreen.feedSpring(x: number, v: number, target: number, rate: number, dt: number): (number, number)
	local delta = x - target
	local decay = math.exp(-rate * dt)
	local push = (v + rate * delta) * dt
	return target + (delta + push) * decay, (v - rate * push) * decay
end

-- (2026-10-08) A pill at its springs' place.
local function placeRow(self: GameplayScreen, row: FeedRow)
	local home = self._rowHome
	local position = UDim2.new(home.X.Scale + row.SlideX, home.X.Offset, row.SlideY, home.Y.Offset)
	if row.Frame.Position ~= position then
		row.Frame.Position = position
	end
end

function GameplayScreen._layoutFeed(self: GameplayScreen, animate: boolean)
	local items = self._feed:GetItems()
	local count = #items
	local used: { [FeedRow]: boolean } = {}
	local reduced = UiFx.IsReducedMotion()
	for order = count, 1, -1 do
		local item = items[order]
		local slot = count - order -- 0 = newest on top
		local targetY = self._rowHome.Y.Scale + slot * self._rowStep
		local row = rowFor(self, item.Id)
		if row == nil then
			-- a free row (2026-10-08: a hidden one first, so a pill still sliding out keeps sliding)
			for pass = 1, 2 do
				for _, candidate in self._rows do
					if candidate.ItemId == nil and not used[candidate] and (pass == 2 or not candidate.Frame.Visible) then
						row = candidate
						break
					end
				end
				if row ~= nil then
					break
				end
			end
			if row == nil then
				continue
			end
			local fresh = row :: FeedRow
			fresh.ItemId = item.Id
			drawRow(self, fresh, item)
			fresh.Frame.Visible = true
			-- (2026-10-08) it glides in from past the screen's edge, starting from rest, at its slot
			fresh.Leaving = false
			fresh.TargetY = targetY
			fresh.SlideY, fresh.SlideVY = targetY, 0
			fresh.SlideX = if animate and not reduced then FEED_ENTER_FROM else 0
			fresh.SlideVX = 0
			placeRow(self, fresh)
		else
			local moving = row :: FeedRow
			moving.TargetY = targetY -- (2026-10-08) _stepFeed glides it there, keeping its speed
			if reduced then
				moving.SlideY, moving.SlideVY = targetY, 0
				placeRow(self, moving)
			end
		end
		used[row :: FeedRow] = true
	end
	for _, row in self._rows do
		if not used[row] and row.ItemId ~= nil then
			row.ItemId = nil
			if reduced then
				row.Frame.Visible = false
				row.Leaving = false
			else
				row.Leaving = true -- (2026-10-08) eases out to the right; _stepFeed hides it past the edge
			end
		end
	end
end

-- (2026-10-08) The pills' slide springs, every frame: in to their place (or out to the right), down to their slot.
function GameplayScreen._stepFeed(self: GameplayScreen, frame: FrameInfo)
	local dt = math.max(frame.Dt, 0)
	if dt <= 0 then
		return
	end
	for _, row in self._rows do
		if not row.Frame.Visible then
			continue
		end
		local targetX = if row.Leaving then FEED_EXIT_TO else 0
		if row.SlideX ~= targetX or row.SlideVX ~= 0 then
			row.SlideX, row.SlideVX = GameplayScreen.feedSpring(row.SlideX, row.SlideVX, targetX, FEED_SPRING, dt)
			if math.abs(row.SlideX - targetX) < 1e-4 and math.abs(row.SlideVX) < 1e-3 then
				row.SlideX, row.SlideVX = targetX, 0
			end
		end
		if row.SlideY ~= row.TargetY or row.SlideVY ~= 0 then
			row.SlideY, row.SlideVY = GameplayScreen.feedSpring(row.SlideY, row.SlideVY, row.TargetY, FEED_SPRING, dt)
			if math.abs(row.SlideY - row.TargetY) < 1e-5 and math.abs(row.SlideVY) < 1e-4 then
				row.SlideY, row.SlideVY = row.TargetY, 0
			end
		end
		if row.Leaving and row.SlideX >= FEED_EXIT_HIDE then
			row.Leaving = false
			row.Frame.Visible = false
			continue
		end
		placeRow(self, row)
	end
end""")

# Step: the springs every frame (after the feed's layout and fitting)
sub("""	self:_fitFeed()
	self:_stepCrosshair(frame, entry)""", """	self:_fitFeed()
	self:_stepFeed(frame) -- (2026-10-08) the pills' slide springs
	self:_stepCrosshair(frame, entry)""")

# FEED_SLIDE and TweenService were only used by the feed's old tweens
sub("local FEED_SLIDE = 0.25\n", "")
if s.count("TweenService:") == 0:
    sub('local TweenService = game:GetService("TweenService")\n', "")

# header note
sub("""(2026-10-08, user request, Figma GameplayPolishing2.0) KillFeed rows are the design's pills""", """(2026-10-08, user request: "Make the kill feed pills slide in smoother") The pills slide on critically damped springs
(_stepFeed, feedSpring): in from past the screen's edge starting from rest, down a slot keeping their speed, out to
the right; no TweenService.
(2026-10-08, user request, Figma GameplayPolishing2.0) KillFeed rows are the design's pills""")

open(dst_path, "w").write(s)
print("ok")
