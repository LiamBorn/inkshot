--!strict
--[[
	Glitch — "Glitch" (Legendary). Titles build, helper C1, 2026-10-12; CONTRACT §3 look module.
	Port of tags.js Glitch: Builder Mono Bold name (tracking 0.04 em), near-white fill with a dark outline over a dark
	backing copy, cyan / magenta RGB-split copies (N:SetSplit) at +-0.035 em that wobble. Boots up: types in one letter
	every 0.045 s behind a blinking cyan block cursor, then a glitch burst. Bursts every 1.9 s (+-50 %, 0.3 s): the
	split jumps to +-0.08-0.18 em, the name tears into 5 horizontal bands shifted up to +-0.45 em (N:SetSlices,
	re-randomised every 0.05 s) and up to 7 digital blocks flash around it. A random letter flickers to a wrong glyph
	for 0.07 s every 0.9 s; pixel dust rises.
	Scanlines "over the text only" (the preview's source-atop pass) are drawn INSIDE the fill: the fill is a vertical
	stripe gradient (0.12 em period) scrolled 0.6 em/s through its Offset (stepped at 15 Hz), so they never touch the
	background.
	Row: tears every 3 s at +-0.2 em, 3 blocks, dust every 0.5 s.
]]

local Titles = script.Parent.Parent
local TitleMath = require(Titles.TitleMath)

local hex = TitleMath.hex
local hash, mix = TitleMath.hash, TitleMath.mix

local MAIN = hex("#f4fbff")
local CYAN = hex("#00e6ff")
local MAGENTA = hex("#ff2bd6")
local WHITE = Color3.new(1, 1, 1)
local CURSOR = hex("#00f0ff")
local BLOCK_COLORS = { CYAN, MAGENTA, WHITE }
local GLYPHS = { "#", "$", "%", "&", "@", "!", "?", "0", "1", "<", ">", "/" }

-- Scanline stripes in em-box space (0 = the em top), a triangle wave of period GAP: dark rows of rgba(10,0,30)
-- over the fill, one on every multiple of GAP. 19 stops from -0.06 to 1.02 em, light at both ends (the clamped
-- colour when the Offset scrolls them); TitleText maps them onto the label and adds a key at 0 (20 max).
local GAP = 0.12
local SCAN = mix(MAIN, hex("#0a001e"), 0.16)
local SCAN_STOPS = table.create(19)
for m = 0, 18 do
	SCAN_STOPS[m + 1] = { -0.06 + m * GAP / 2, if m % 2 == 0 then MAIN else SCAN }
end

local Z_CURSOR, Z_BLOCK = 11, 12

return {
	Id = "Glitch",
	Font = Font.new("rbxasset://fonts/families/BuilderMono.json", Enum.FontWeight.Bold),
	SizeClass = "Standard",
	TextScale = 1,
	Tracking = 32 * 0.04,
	PerLetter = true,

	Build = function(ctx)
		local N, S, State = ctx.Name, ctx.S, ctx.State
		local size = S.size
		State.fill = { Stops = SCAN_STOPS, Rotation = 90, Offset = 0 }
		N:SetFill(State.fill)
		N:SetStroke(size * 0.05, hex("#0d0a24"))
		N:SetShadow(0, 0, hex("#05040c"), 0.55) -- the dark backing copy (preview: black, 0.06 em stroke, 0.55)
		State.typed, State.swapI, State.swapCh = 0, -1, ""
		State.slices = {}
		State.list = {}
		for b = 1, 5 do
			State.slices[b] = { 0, 0, 0 }
		end
		local ls = table.create(N.Count)
		for i = 1, N.Count do
			ls[i] = {}
		end
		N:SetLetters(function(i: number)
			local j = i - 1
			local st = ls[i]
			if j >= State.typed then
				st.a, st.ch = 0, nil
				return st
			elseif j == State.swapI then
				st.a, st.ch = nil, State.swapCh
				return st
			end
			return nil
		end)
	end,

	Draw = function(ctx, t: number)
		local P, N, S, State = ctx.P, ctx.Name, ctx.S, ctx.State
		local size, row = S.size, S.row
		local W = N.Width
		local n = N.Count
		local typeEnd = 0.08 + n * 0.045
		local typed = math.min(n, math.floor((t - 0.08) / 0.045) + 1)

		-- burst windows: one right after typing, then every 1.9 s (+-50 %)
		local burst = t > typeEnd and t < typeEnd + 0.3
		TitleMath.eachEvent(t, 101, if row then 3 else 1.9, 0.3, 0.5, function()
			burst = true
		end, typeEnd + 0.4)
		local step = math.floor(t / 0.05)
		local split = if burst
			then size * (0.08 + 0.1 * hash(102, step)) * (if hash(103, step) < 0.5 then -1 else 1)
			else size * 0.035 * (1 + 0.4 * math.sin(t * 9))
		N:SetSplit(-split, split, 0.85, CYAN, MAGENTA)

		-- the wrong-glyph flicker
		local swapI, swapCh = -1, ""
		TitleMath.eachEvent(t, 104, 0.9, 0.07, 0.8, function(k)
			swapI = math.floor(hash(105, k) * n)
			swapCh = GLYPHS[math.floor(hash(106, k) * 12) + 1]
		end, typeEnd + 0.4)
		State.typed, State.swapI, State.swapCh = typed, swapI, swapCh

		-- scanlines scroll down inside the fill, stepped at 15 Hz (a new offset rebuilds every letter's gradient)
		State.fill.Offset = (math.floor(t * 15) / 15 * 0.6) % GAP
		N:SetFill(State.fill)

		-- slice tears
		local list = State.list
		table.clear(list)
		if burst then
			local ch = size * 2.4
			local y0 = 0
			for b = 0, 4 do
				local hgt = if b == 4 then ch - y0 else ch * (0.12 + 0.2 * hash(107, step, b))
				local dx = 0
				if hash(108, step, b) < 0.45 then
					dx = (hash(109, step, b) - 0.5) * size * (if row then 0.4 else 0.9)
				end
				if hgt > 0 then
					local s = State.slices[b + 1]
					s[1], s[2], s[3] = y0 - ch / 2, y0 + hgt - ch / 2, dx
					table.insert(list, s)
				end
				y0 += hgt
				if y0 >= ch then
					break
				end
			end
		end
		N:SetSlices(if #list > 0 then list else nil)

		-- block cursor while typing
		if t < typeEnd + 0.25 and math.floor(t / 0.12) % 2 == 0 then
			local cx = -W / 2
			if typed > 0 then
				local li = math.min(n, typed)
				cx = N:LetterX(li) + N:LetterW(li) / 2 + size * 0.12
			end
			P:Rect(cx + size * 0.16, 0, size * 0.32, size * 0.7, 0, CURSOR, 0.9, Z_CURSOR)
		end

		-- digital blocks
		if burst then
			for b = 0, (if row then 3 else 7) - 1 do
				local x = (hash(110, step, b) - 0.5) * (W + size * 1.5)
				local y = (hash(111, step, b) - 0.5) * size * 1.4
				local w = size * (0.2 + 0.9 * hash(112, step, b))
				local h = size * (0.06 + 0.12 * hash(113, step, b))
				P:Rect(x + w / 2, y + h / 2, w, h, 0, BLOCK_COLORS[math.floor(hash(114, step, b) * 3) + 1], 0.85, Z_BLOCK)
			end
		end

		-- pixel dust
		TitleMath.eachEvent(t, 115, if row then 0.5 else 0.18, 1.2, 1, function(k, u)
			local x = (hash(116, k) - 0.5) * (W + size)
			local y = size * 0.3 - u * size * 1.2
			local s = size * 0.06
			P:Rect(x + s / 2, y + s / 2, s, s, 0, if hash(117, k) < 0.5 then CYAN else MAGENTA, (1 - u) * 0.9, Z_BLOCK + 0.1)
		end, typeEnd)
	end,
}
