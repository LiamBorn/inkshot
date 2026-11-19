--!strict
--[[
	Easing — pure easing curves for HUD animation (all take t in [0, 1], clamp outside).
	The HUD animates in its own frame loop (not TweenService) so the preview can freeze time and tests
	can step it deterministically.
]]

local Easing = {}

local function clamp01(t: number): number
	if t ~= t then
		return 0
	end
	return math.clamp(t, 0, 1)
end

Easing.clamp01 = clamp01

function Easing.lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

function Easing.outCubic(t: number): number
	local x = 1 - clamp01(t)
	return 1 - x * x * x
end

function Easing.inCubic(t: number): number
	local x = clamp01(t)
	return x * x * x
end

function Easing.inOutSine(t: number): number
	return -(math.cos(math.pi * clamp01(t)) - 1) / 2
end

function Easing.outQuad(t: number): number
	local x = clamp01(t)
	return 1 - (1 - x) * (1 - x)
end

-- Overshooting ease (INKWAVE judge bars use overshoot 2.2).
function Easing.outBack(t: number, overshoot: number?): number
	local s = overshoot or 1.70158
	local x = clamp01(t) - 1
	return 1 + (s + 1) * x * x * x + s * x * x
end

-- Elastic pop used for banners and countdown numbers.
function Easing.outElastic(t: number): number
	local x = clamp01(t)
	if x == 0 or x == 1 then
		return x
	end
	return 2 ^ (-10 * x) * math.sin((x * 10 - 0.75) * (2 * math.pi) / 3) + 1
end

-- 0 -> 1 over [a, b] with a smooth start and end.
function Easing.smoothstep(a: number, b: number, x: number): number
	if b == a then
		return if x >= b then 1 else 0
	end
	local t = clamp01((x - a) / (b - a))
	return t * t * (3 - 2 * t)
end

-- Fraction of [start, start + duration] elapsed at `now`, clamped to [0, 1].
function Easing.progress(now: number, start: number, duration: number): number
	if duration <= 0 then
		return if now >= start then 1 else 0
	end
	return clamp01((now - start) / duration)
end

return Easing
