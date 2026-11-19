#!/usr/bin/env python3
"""Exact-text edits: received/GooWipe.lua -> new/GooWipe.lua (a smoother respawn wipe, 2026-10-08)."""
import sys

src_path, dst_path = sys.argv[1], sys.argv[2]
s = open(src_path).read()


def sub(old, new):
    global s
    n = s.count(old)
    if n != 1:
        sys.exit(f"expected 1 match, found {n}: {old[:90]!r}")
    s = s.replace(old, new)


# header
sub("""	Pure: GooWipe.coverDiameter(t), GooWipe.revealDiameter(u, from, to), GooWipe.clearDiameter(width, height).
]]""", """	Pure: GooWipe.coverDiameter(t), GooWipe.revealDiameter(u, from, to), GooWipe.clearDiameter(width, height).
	(2026-10-08, user request: "Make the respawn transition tween smoother too") Nothing jumps any more: the ink
	closes in from the screen's edges onto the glow dot over Close (easing to a stop: closeDiameter) instead of
	flipping on in one frame, and only then counts as covered (CoverLead grows by Close, so the timer's respawn
	still lands under a full cover); the dot swells with a smoothstep; the hole opens from rest and keeps speeding
	up (revealDiameter: no jump to full speed) over a longer Reveal; the glow keeps breathing and fades smoothly as
	it opens. Reduced motion: the cover fades in over Close and fades out on release.
]]""")

# constants
sub("""GooWipe.WaitGrow = 0.35 -- s
GooWipe.Reveal = 0.42 -- s
GooWipe.Linear = 0.55 -- screen widths of the reveal's steady part (then it speeds up)
GooWipe.Spin = 25 -- degrees per second: the blob turns a little as it opens
GooWipe.Hold = 0.12
GooWipe.CoverLead = 0.2 -- the cover is instant: RespawnFlow starts it this long before the timer's respawn
""", """GooWipe.WaitGrow = 0.35 -- s
GooWipe.Close = 0.25 -- (2026-10-08) s: the ink closes in from the edges onto the glow dot (then it is covered)
GooWipe.Reveal = 0.6 -- s (2026-10-08: was 0.42 with a jump to full speed)
GooWipe.RevealEase = 0.55 -- (2026-10-08) the reveal's u^2 share (the rest is u^4): from rest, then faster
GooWipe.Spin = 25 -- degrees per second: the blob turns a little as it opens
GooWipe.Hold = 0.12 -- least seconds fully covered (after the close)
GooWipe.CoverLead = 0.2 + GooWipe.Close -- RespawnFlow starts the timer's cover this long before the respawn
""")

sub("""	_releaseAt: number?, -- s after the start the reveal begins
	_revealFrom: number,""", """	_releaseAt: number?, -- s after the start the reveal begins
	_revealFrom: number,
	_closeFrom: number, -- (2026-10-08) the hole's diameter when the close starts (past the screen's corners)""")

sub("""export type Phase = "Covered" | "Clearing" | "Done\"""", """export type Phase = "Closing" | "Covered" | "Clearing" | "Done\"""")

# pure functions
sub("""-- The hole's diameter (screen widths) `t` seconds into the cover: the glow dot swelling while it waits.
function GooWipe.coverDiameter(t: number): number
	local u = math.clamp(t / GooWipe.WaitGrow, 0, 1)
	local eased = 1 - (1 - u) * (1 - u)
	return GooWipe.StartDiameter + (GooWipe.WaitDiameter - GooWipe.StartDiameter) * eased
end

-- The hole's diameter at reveal progress `u` (0..1) from `from` to `to` (screen widths): steady, then faster.
function GooWipe.revealDiameter(u: number, from: number, to: number): number
	u = math.clamp(u, 0, 1)
	local steady = math.min(GooWipe.Linear, math.max(0, to - from))
	return from + steady * u + (to - from - steady) * u ^ 4
end""", """-- (2026-10-08) The hole's diameter `t` seconds into the close: from `from` (open past the corners) onto the glow
-- dot, fast at first (still off screen) and easing to a stop on the dot.
function GooWipe.closeDiameter(t: number, from: number): number
	local u = math.clamp(t / GooWipe.Close, 0, 1)
	local eased = 1 - (1 - u) ^ 3
	return from + (GooWipe.StartDiameter - from) * eased
end

-- The hole's diameter (screen widths) `t` seconds into the cover (after the close): the glow dot swelling while it
-- waits (2026-10-08: a smoothstep, so it starts from rest where the close stopped).
function GooWipe.coverDiameter(t: number): number
	local u = math.clamp(t / GooWipe.WaitGrow, 0, 1)
	local eased = u * u * (3 - 2 * u)
	return GooWipe.StartDiameter + (GooWipe.WaitDiameter - GooWipe.StartDiameter) * eased
end

-- The hole's diameter at reveal progress `u` (0..1) from `from` to `to` (screen widths): (2026-10-08) from rest, then
-- ever faster (RevealEase u^2 + the rest u^4), about a third of the screen wide halfway, past the corners at the end.
function GooWipe.revealDiameter(u: number, from: number, to: number): number
	u = math.clamp(u, 0, 1)
	local ease = GooWipe.RevealEase
	return from + (to - from) * (ease * u * u + (1 - ease) * u ^ 4)
end

-- (2026-10-08) The glow's strength `t` seconds after the start: it breathes gently.
local function breathe(t: number): number
	return 0.85 + 0.15 * math.sin(t * 9)
end""")

# StepAt
sub("""	local rotation = GooWipe.Spin * t
	local releaseAt = self._releaseAt
	if releaseAt == nil or t < releaseAt then
		-- covered: the glow dot, gently breathing
		local diameter = GooWipe.coverDiameter(t)
		self._shown = diameter
		draw(view, diameter, rotation, 0.85 + 0.15 * math.sin(t * 9))
		if not self._covered then""", """	local rotation = GooWipe.Spin * t
	local releaseAt = self._releaseAt
	local reduced = UiFx.IsReducedMotion()
	if (releaseAt == nil or t < releaseAt) and t < GooWipe.Close then
		-- (2026-10-08) closing: the ink flows in from the edges onto the glow dot (reduced motion: the cover fades in)
		local p = t / GooWipe.Close
		if reduced then
			local diameter = GooWipe.StartDiameter
			self._shown = diameter
			draw(view, diameter, rotation, breathe(t) * p)
			view.Hole.ImageTransparency = 1 - p
			for _, panel in view.Panels do
				panel.BackgroundTransparency = 1 - p
			end
		else
			local diameter = GooWipe.closeDiameter(t, self._closeFrom)
			self._shown = diameter
			draw(view, diameter, rotation, breathe(t) * math.clamp(p * 2 - 1, 0, 1))
		end
		return
	end
	if releaseAt == nil or t < releaseAt then
		-- covered: the glow dot, gently breathing
		if reduced then
			view.Hole.ImageTransparency = 0
			for _, panel in view.Panels do
				panel.BackgroundTransparency = 0
			end
		end
		local diameter = GooWipe.coverDiameter(t - GooWipe.Close)
		self._shown = diameter
		draw(view, diameter, rotation, breathe(t))
		if not self._covered then""")

sub("""		local diameter = GooWipe.revealDiameter(u, self._revealFrom, target)
		self._shown = diameter
		draw(view, diameter, rotation, 0.9 * (1 - 0.75 * math.clamp(u, 0, 1)))""", """		local diameter = GooWipe.revealDiameter(u, self._revealFrom, target)
		self._shown = diameter
		-- (2026-10-08) the glow keeps breathing and fades smoothly as the hole opens
		local fadeOut = math.clamp(u, 0, 1)
		draw(view, diameter, rotation, breathe(t) * (1 - 0.8 * fadeOut * fadeOut * (3 - 2 * fadeOut)))""")

sub("""	if UiFx.IsReducedMotion() then
		-- no opening: the cover fades out""", """	if reduced then
		-- no opening: the cover fades out""")

# Play: the close starts from the open hole
sub("""		_revealFrom = GooWipe.WaitDiameter,
		_shown = 0,""", """		_revealFrom = GooWipe.WaitDiameter,
		_closeFrom = 2,
		_shown = 0,""")
sub("""	self._view = view
	for _, object in view.Hidden do""", """	self._view = view
	-- (2026-10-08) the close starts with the hole open past the screen's corners
	local size = view.Root.AbsoluteSize
	self._closeFrom = GooWipe.clearDiameter(size.X, size.Y)
	for _, object in view.Hidden do""")

# Release: Hold counts from the end of the close
sub("""	self._releaseAt = math.max(t, self._options.Hold or GooWipe.Hold)""", """	self._releaseAt = math.max(t, GooWipe.Close + (self._options.Hold or GooWipe.Hold)) -- (2026-10-08) covered first""")

# GetPhase
sub("""	return if self._releaseAt ~= nil then "Clearing" else "Covered\"""", """	if not self._covered then
		return "Closing" -- (2026-10-08)
	end
	return if self._releaseAt ~= nil then "Clearing" else "Covered\"""")

open(dst_path, "w").write(s)
print("ok")
