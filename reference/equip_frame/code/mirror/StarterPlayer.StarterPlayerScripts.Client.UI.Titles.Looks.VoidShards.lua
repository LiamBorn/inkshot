--!strict
--[[
	VoidShards — "Void Shards" (Legendary, Set 2). Titles build, helper C3, 2026-10-12; CONTRACT §3 look module.
	Port of tags2.js VoidShards: a dark void cloud with a purple rim; 9 violet crystal shards (Shard art) on tilted
	elliptical orbits pass behind and in front of a glowing violet Zekton name (1.12x, bolded by a stroke in its own
	fill gradient plus a dark glow copy); purple glints twinkle. Equip: the shards implode from 4x radius (0.7 s) as the
	void forms. Row: a dark haze + 3 small shards. The purple rim puffs / shard glows ("lighter") use normal blending.
]]

local Titles = script.Parent.Parent
local TitleMath = require(Titles.TitleMath)

local hex = TitleMath.hex
local hash, lerp, clamp01 = TitleMath.hash, TitleMath.lerp, TitleMath.clamp01
local E = TitleMath.E
local TAU = TitleMath.TAU

local TEXT_SCALE = 1.12
local FILL = { Stops = { { 0, hex("#f7e2ff") }, { 1, hex("#b56bff") } }, Rotation = 90 }
local DARK_GLOW = hex("#14002a")
local PURPLE = hex("#8a3cff")
local TWINKLE = hex("#c79bff")
local WHITE = Color3.new(1, 1, 1)
-- the preview stroked each shard with white (0.65): a white copy of the art, 1.14x, just behind a front shard
local RIM_SCALE = 1.14
local VOID = { hex("#0a0418"), hex("#1a0a33"), hex("#120626") }
local RIM = { hex("#5a1ad8"), hex("#8a3cff") }

local Z_VOID, Z_RIM, Z_BACK, Z_FRONT, Z_TWINKLE = 1, 2, 3, 12, 15

return {
	Id = "VoidShards",
	Font = Font.new("rbxasset://fonts/families/Zekton.json"),
	SizeClass = "Showcase",
	TextScale = TEXT_SCALE,
	Tracking = 0,
	PerLetter = false,

	Build = function(ctx)
		local N, S, State = ctx.Name, ctx.S, ctx.State
		local size, row = S.size, S.row
		local k = if row then 0.5 else 1
		local W = N.Width / TEXT_SCALE -- the preview measures W at S.size
		N:SetFill(FILL)
		N:SetStroke(size * 0.04, FILL)
		-- engine.js stroked the glow letter by letter, so neighbours overlapped (~1.5x); one word label gets it at once
		N:SetGlow({ { size * 0.12, DARK_GLOW, 0.95 }, { size * 0.26, PURPLE, 0.24 } })
		State.void = {
			seed = 2001,
			n = if row then 4 else 9,
			rx = W * 0.45 + size * 0.4 * k,
			ry = size * 0.7 * k,
			size = { size * 0.9 * k, size * 1.6 * k },
			colors = VOID,
			alpha = 0.9,
			spin = 0.15,
			grow = 0,
		}
		State.rim = {
			seed = 2002,
			n = if row then 3 else 6,
			rx = W * 0.55 + size * 0.5 * k,
			ry = size * 0.8 * k,
			size = { size * 0.7 * k, size * 1.2 * k },
			colors = RIM,
			alpha = 0.3,
			spin = 0.2,
			grow = 0,
		}
		-- per-shard constants (hash seeds 2003-2010)
		local n = if row then 3 else 9
		local shards = table.create(n)
		for i = 0, n - 1 do
			shards[i + 1] = {
				rx = W * 0.35 + size * (0.3 + 0.7 * hash(2003, i)) * k,
				ry = size * (0.35 + 0.45 * hash(2004, i)) * k,
				speed = (0.4 + 0.5 * hash(2005, i)) * (if hash(2006, i) < 0.5 then 1 else -1),
				phase = hash(2007, i) * TAU,
				tilt = (hash(2008, i) - 0.5) * 0.8,
				s = size * (0.2 + 0.22 * hash(2009, i)) * k,
				spin = (hash(2010, i) - 0.5) * 3,
				i = i,
				x = 0,
				y = 0,
				front = false,
				rot = 0,
			}
		end
		State.shards = shards
	end,

	Draw = function(ctx, t: number)
		local P, N, S, Sh, State = ctx.P, ctx.Name, ctx.S, ctx.Sh, ctx.State
		local size, row = S.size, S.row
		local W = N.Width / TEXT_SCALE
		local k = if row then 0.5 else 1
		local grow = E.outCubic(clamp01(t / 0.6))

		-- the void and its purple rim
		local void, rim = State.void, State.rim
		void.grow, rim.grow = grow, grow
		Sh.puffCloud(P, t, void, Z_VOID)
		Sh.puffCloud(P, t, rim, Z_RIM)

		-- shards on tilted orbits (implode from 4x on equip); the far half passes behind the name
		local imp = lerp(4, 1, E.outCubic(clamp01(t / 0.7)))
		local sa = clamp01(t / 0.3)
		for _, p in State.shards do
			local th = t * p.speed + p.phase
			local x, y = math.cos(th) * p.rx * imp, math.sin(th) * p.ry * imp
			local c, s = math.cos(p.tilt), math.sin(p.tilt)
			p.x, p.y = x * c - y * s, x * s + y * c
			p.front = math.sin(th) > 0
			p.rot = t * p.spin + p.i
			if not p.front then
				Sh.shard(P, p.x, p.y, p.s * 0.8, p.rot, 0.6 * sa, Z_BACK) -- (no rim copy: it would show through)
			end
		end

		N:SetTransform(0, 0, 1, 0, clamp01((t - 0.2) / 0.3))

		for _, p in State.shards do
			if p.front then
				Sh.softDot(P, p.x, p.y, p.s * 1.4, PURPLE, 0.35, Z_FRONT)
				Sh.shard(P, p.x, p.y, p.s * RIM_SCALE, p.rot, 0.65 * sa, Z_FRONT + 0.1, WHITE, WHITE)
				Sh.shard(P, p.x, p.y, p.s, p.rot, sa, Z_FRONT + 0.2)
			end
		end

		-- purple glints
		TitleMath.eachEvent(t, 2011, if row then 0.7 else 0.25, 0.7, 1, function(kk, u, age)
			local x = (hash(2012, kk) - 0.5) * (W + size * 1.4 * k)
			local y = (hash(2013, kk) - 0.5) * size * 1.4 * k
			Sh.star4(P, x, y, size * 0.12 * k * math.sin(math.pi * u), age, TWINKLE, 0.9, Z_TWINKLE, false)
		end, 0.5)
	end,
}
