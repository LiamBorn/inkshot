--!strict
--[[
	AcidSplat — "Acid Splat" (Rare, Set 2). Titles build, helper C3, 2026-10-12; CONTRACT §3 look module.
	Port of tags2.js AcidSplat: lime acid goo behind a lime FredokaOne name — 5 goo blobs (SplatHoles art: holes burned
	through, darker rim) slam in (0 -> 1.15 -> 1, back-out 2.2) and wobble +-5 %, each with a soft yellow-lime highlight
	where the preview's radial gradient was; a fresh splat (Splat1-3) plops on every 2.2 s and fades; 3 drips grow and
	fall on a 2.4 s cycle; equip throws a 10-drop spray. Row: 2 flat blobs + 1 drip.
	The preview cut its holes through the whole goo layer (an off-screen canvas, destination-out); UI can't erase, so the
	holes are the SplatHoles art's own (they move with each blob).
]]

local Titles = script.Parent.Parent
local TitleMath = require(Titles.TitleMath)

local hex = TitleMath.hex
local hash, clamp01 = TitleMath.hash, TitleMath.clamp01
local E = TitleMath.E
local TAU = TitleMath.TAU

local FILL = { Stops = { { 0, hex("#f6ff9a") }, { 1, hex("#a6ec2a") } }, Rotation = 90 }
local STROKE = hex("#1f3a05")
local SHADOW = hex("#0a1a02")
local GOO = hex("#42a814") -- the blob bodies: the preview's gradient ends at #3a9a10 (the art's rim darkens it further)
local GOO_HOT = hex("#e2ff62")
local GOO_CORE = hex("#f8ffb4")
local PLOP = hex("#b6f22a")
local DRIP = hex("#7ad81a")

-- { x (x W), y (x size x k), radius (x size x k) }
local BLOBS = { { -0.3, -0.05, 0.95 }, { 0.28, 0.08, 0.85 }, { -0.02, -0.38, 0.7 }, { 0.5, -0.3, 0.5 }, { -0.55, 0.25, 0.5 } }
local BLOBS_ROW = { { -0.25, 0, 0.75 }, { 0.25, 0.05, 0.7 } }

local HOLES_PX = 256 / 84 -- SplatHoles art: splat r = 84 of 256
local Z_GOO, Z_PLOP, Z_DRIP, Z_SPRAY = 2, 3, 5, 6

return {
	Id = "AcidSplat",
	Font = Font.new("rbxasset://fonts/families/FredokaOne.json"),
	SizeClass = "Showcase",
	TextScale = 1,
	Tracking = 0,
	PerLetter = false,

	Build = function(ctx)
		local N, size = ctx.Name, ctx.S.size
		N:SetFill(FILL)
		N:SetStroke(size * 0.09, STROKE)
		N:SetShadow(0, size * 0.07, SHADOW, 0.6)
	end,

	Draw = function(ctx, t: number)
		local P, N, S, Sh = ctx.P, ctx.Name, ctx.S, ctx.Sh
		local size, row = S.size, S.row
		local W = N.Width
		local k = if row then 0.5 else 1

		-- goo blobs: bodies first, then their highlights (the preview's per-blob radial gradient)
		local slam = E.outBack(clamp01(t / 0.35), 2.2)
		local blobs = if row then BLOBS_ROW else BLOBS
		if slam > 0.003 then
			for i, b in blobs do
				local i0 = i - 1
				local r = size * b[3] * k * slam * (1 + 0.05 * math.sin(t * 2.2 + i0 * 1.7))
				local d = r * HOLES_PX
				-- small turns keep the art's top-left shading roughly on top, like the gradient's highlight
				local rot = (hash(2100 + i0, 3, 2) - 0.5) * 1.2
				P:Image("SplatHoles", b[1] * W, b[2] * size * k, d, d, rot, GOO, 1, Z_GOO)
			end
			for i, b in blobs do
				local i0 = i - 1
				local r = size * b[3] * k * slam * (1 + 0.05 * math.sin(t * 2.2 + i0 * 1.7))
				local x, y = b[1] * W, b[2] * size * k - r * 0.3
				-- small enough to stay on the goo (the preview clipped its gradient to it)
				Sh.softDot(P, x, y, r * 0.72, GOO_HOT, 1, Z_GOO + 0.1)
				Sh.softDot(P, x, y, r * 0.3, GOO_CORE, 0.8, Z_GOO + 0.1)
			end
		end

		-- a fresh splat plops on every 2.2 s and fades
		TitleMath.eachEvent(t, 2101, 2.2, 2.2, 0.4, function(kk, u, age)
			local x = (hash(2102, kk) - 0.5) * W * 1.1
			local y = (hash(2103, kk) - 0.5) * size * k
			local a = if u < 0.7 then 1 else 1 - (u - 0.7) / 0.3
			Sh.splat(P, x, y, size * 0.45 * k * E.outBack(clamp01(age / 0.2), 2.5), 2104 + kk, PLOP, a, Z_PLOP)
		end, 0.8)

		-- drips under the goo: grow, stretch, let go
		if t >= 0.4 then
			local ndrip = if row then 1 else 3
			local top = size * 0.45 * k
			local rr = size * 0.09 * k
			for d = 0, ndrip - 1 do
				local x = (d - (ndrip - 1) / 2) * W * 0.4
				local cyc = ((t - 0.4 - d * 0.7) % 2.4 + 2.4) % 2.4
				local len = size
					* k
					* (if cyc < 1.6 then 0.2 + 0.7 * E.inOutSine(cyc / 1.6) else 0.9 * (1 - E.outCubic((cyc - 1.6) / 0.8)))
				Sh.drip(P, x, top, len, rr, DRIP, 1, Z_DRIP)
				if cyc >= 1.6 then
					local v = (cyc - 1.6) / 0.8
					Sh.drop(P, x, top + size * 0.9 * k + size * 1.4 * E.inQuad(v), rr, 1.3, DRIP, 1 - v, Z_DRIP)
				end
			end
		end

		-- equip spray
		if t < 0.7 and not row then
			local u = clamp01(t / 0.7)
			local d = (W * 0.5 + size * 0.8) * E.outCubic(u)
			for i = 0, 9 do
				local a = (i / 10) * TAU + 0.3
				Sh.drop(P, math.cos(a) * d, math.sin(a) * d * 0.6, size * 0.07, 1.2, PLOP, 1 - u, Z_SPRAY)
			end
		end

		N:SetTransform(0, 0, 1, 0, clamp01((t - 0.1) / 0.2))
	end,
}
