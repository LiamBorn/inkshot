--!strict
--[[
	StormVortex — "Storm Vortex" (Legendary, Set 2). Titles build, helper C3, 2026-10-12; CONTRACT §3 look module.
	Port of tags2.js StormVortex: 5 cyan energy arcs whip around an ice-cyan Roboto Bold name on tilted elliptical
	orbits over a dark storm core (smoke puffs), with bright heads; the half of each arc behind the name draws under
	it; a tiny cyan lightning crackle every ~0.7 s. Equip: the vortex spins up from still (0.8 s) and the name pops in
	(back-out 2). Row: two flat arcs circling the name.
	Arcs: painter Lines, decimated from the preview's 22 segments to 10 (8 in a row); each segment is one Frame whose
	UIStroke rim is the cyan glow (the preview's 3x-wide glow stroke under the white core; a little wider and stronger
	here, since the preview added it onto the scene and its overlaps brightened).
]]

local Titles = script.Parent.Parent
local TitleMath = require(Titles.TitleMath)

local hex = TitleMath.hex
local hash, clamp01 = TitleMath.hash, TitleMath.clamp01
local E = TitleMath.E
local TAU = TitleMath.TAU

local FILL = { Stops = { { 0, hex("#f0ffff") }, { 1, hex("#5fe6ff") } }, Rotation = 90 }
local STROKE = hex("#002a33")
local CYAN = hex("#2fd8ff")
local SHADOW = hex("#000a0e")
local CORE = hex("#d8ffff")
local GLOW = hex("#8eeaff") -- #2fd8ff at 0.35, added onto the scene -> paler and stronger painted over
local HEAD = hex("#d8fcff")
local WHITE = Color3.new(1, 1, 1)
local CRACKLE = hex("#e8ffff")
local STORM = { hex("#06141a"), hex("#0a1f26"), hex("#041015") }

local SEGMENTS, SEGMENTS_ROW = 10, 8
local Z_STORM, Z_BACK, Z_FRONT, Z_CRACKLE = 1, 5, 13, 14

local function drawArcs(P: any, Sh: any, arcs: { any }, t: number, size: number, k: number, spin: number, front: boolean, z: number, nseg: number)
	for _, a in arcs do
		local head = t * a.speed * spin + a.phase
		local px, py = 0, 0
		for s = 0, nseg do
			local f = s / nseg
			local th = head - f * a.len
			local x0, y0 = math.cos(th) * a.rx, math.sin(th) * a.ry
			local x, y = x0 * a.c - y0 * a.s, x0 * a.s + y0 * a.c
			local isFront = math.sin(th) > 0
			if isFront == front then
				if s > 0 then
					local w = size * 0.09 * (1 - f) * k + 0.5
					local fade = (1 - f) * spin
					P:Line(px, py, x, y, w, CORE, fade, z, w * 1.25, GLOW, 0.7 * fade)
				else
					-- the head: the preview's added glow saturated to white, so a soft glow + a small white core
					Sh.softDot(P, x, y, size * 0.2 * k, HEAD, spin, z + 0.1)
					P:Circle(x, y, size * 0.065 * k + 0.5, WHITE, 0.9 * spin, z + 0.2)
				end
			end
			px, py = x, y
		end
	end
end

return {
	Id = "StormVortex",
	Font = Font.new("rbxasset://fonts/families/Roboto.json", Enum.FontWeight.Bold),
	SizeClass = "Showcase",
	TextScale = 1,
	Tracking = 0,
	PerLetter = false,

	Build = function(ctx)
		local N, S, State = ctx.Name, ctx.S, ctx.State
		local size, row = S.size, S.row
		local k = if row then 0.5 else 1
		local W = N.Width
		N:SetFill(FILL)
		N:SetStroke(size * 0.05, STROKE)
		-- engine.js stroked the glow letter by letter, so neighbours overlapped (~1.5x); one word label gets it at once
		N:SetGlow({ { size * 0.24, CYAN, 0.22 } })
		N:SetShadow(0, size * 0.06, SHADOW, 0.6)
		State.storm = {
			seed = 2301,
			n = if row then 4 else 8,
			rx = W * 0.4 + size * 0.35 * k,
			ry = size * 0.6 * k,
			size = { size * 0.8 * k, size * 1.5 * k },
			colors = STORM,
			alpha = 0.85,
			spin = 0.3,
			grow = 0,
		}
		-- per-arc constants (hash seeds 2302-2307)
		local n = if row then 2 else 5
		local arcs = table.create(n)
		for i = 0, n - 1 do
			local tilt = if row then 0 else (hash(2304, i) - 0.5) * 1.2
			arcs[i + 1] = {
				rx = W * 0.45 + size * (0.35 + 0.5 * hash(2302, i)) * k,
				ry = size * (0.3 + 0.45 * hash(2303, i)) * k,
				c = math.cos(tilt),
				s = math.sin(tilt),
				speed = 2.2 + 1.5 * hash(2305, i),
				phase = hash(2306, i) * TAU,
				len = 1.3 + 0.8 * hash(2307, i),
			}
		end
		State.arcs = arcs
	end,

	Draw = function(ctx, t: number)
		local P, N, S, Sh, State = ctx.P, ctx.Name, ctx.S, ctx.Sh, ctx.State
		local size, row = S.size, S.row
		local W = N.Width
		local k = if row then 0.5 else 1
		local spin = E.outCubic(clamp01(t / 0.8))
		local nseg = if row then SEGMENTS_ROW else SEGMENTS

		local storm = State.storm
		storm.grow = spin
		Sh.puffCloud(P, t, storm, Z_STORM)

		drawArcs(P, Sh, State.arcs, t, size, k, spin, false, Z_BACK, nseg)
		local pop = if t < 0.6 then E.outBack(clamp01((t - 0.2) / 0.4), 2) else 1
		N:SetTransform(0, 0, pop, 0, 1)
		drawArcs(P, Sh, State.arcs, t, size, k, spin, true, Z_FRONT, nseg)

		-- lightning crackle every ~0.7 s
		if not row then
			local minSeg = math.max(3, size * 0.17)
			TitleMath.eachEvent(t, 2308, 0.7, 0.15, 0.8, function(kk, u)
				local a0 = hash(2309, kk) * TAU
				local a1 = a0 + 0.6 + hash(2310, kk)
				local R0 = W * 0.5 + size * 0.4
				local pts = TitleMath.boltPoints(
					math.cos(a0) * R0,
					math.sin(a0) * size * 0.6,
					math.cos(a1) * R0,
					math.sin(a1) * size * 0.6,
					2311 + kk,
					math.floor(t / 0.04),
					0.4,
					3
				)
				Sh.strokePath(P, pts, size * 0.03, CRACKLE, 1 - u, Z_CRACKLE, minSeg, size * 0.025, CYAN, 0.3 * (1 - u))
			end, 0.8)
		end
	end,
}
