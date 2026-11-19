--!strict
--[[
	Inferno — "Inferno" (Epic). Titles build, helper C1, 2026-10-12; CONTRACT §3 look module (+ PLAN §3.1 #06 Rig).
	Port of tags.js Inferno: Bangers name (tracking 0.03 em) with a vertical fire gradient whose offset flickers (two
	sines, 11 and 17.3 rad/s), dark red outline, flickering orange glow, warm drop shadow. Five flame licks behind the
	top edge, each grown in when its letter lights and flickering at its own rate; embers rise in front. Ignites left to
	right on equip: each letter goes from charcoal (0.55) to a white flash to the fire gradient, scaling 1.25 to 1 over
	0.18 s, 0.06 s after the one before; then the whole title "breathes" (1 +- 0.02, 5.1 and 8.7 rad/s).
	Rig (Overhead, Full LOD): a 3-D ember ParticleEmitter at the title's base (HeadTop + 1.05 studs, the billboard's
	bottom edge) per PLAN; while it runs the 2-D embers are not drawn.
	The gradient-offset / glow flicker is stepped at 15 Hz (a new offset rebuilds every letter's gradient).
	Row: 2 smaller flames + embers every 0.35 s (half the rise speed).
]]

local Titles = script.Parent.Parent
local TitleMath = require(Titles.TitleMath)
local TitlePainter = require(Titles.TitlePainter)

local hex = TitleMath.hex
local hash, clamp01, mix = TitleMath.hash, TitleMath.clamp01, TitleMath.mix
local WHITE = Color3.new(1, 1, 1)

local STOPS = { { 0, hex("#fff4a8") }, { 0.3, hex("#ffc22a") }, { 0.62, hex("#ff6a1a") }, { 1, hex("#d0161c") } }
local CHARCOAL = hex("#3a2626")
local FLASH_TO = hex("#ffc22a")
local EMBER_HOT = hex("#ffe27a")
local EMBER_COOL = hex("#ff3a12")
local EMBER_CORE = hex("#fff0b0")

local Z_FLAME, Z_EMBER = 5, 15
local RIG_LIFT = -0.15 -- studs from HeadTop to about the name's centre (head top + Lift 0.65 + NameRise 0.49; HeadTop is ~1.3 over the head top)
local RATE = 15 -- Hz of the gradient / glow flicker

local function litAt(i: number): number -- i 0-based
	return 0.05 + i * 0.06
end

local function rig(ctx: any, world: any): (() -> ())?
	local head = world.HeadTop
	if head == nil or not head:IsA("Attachment") then
		return nil
	end
	local part = head.Parent
	local anchor: Attachment? = nil
	local holder: Instance = head
	if part and part:IsA("BasePart") then
		local a = Instance.new("Attachment")
		a.Name = "TitleEmbers"
		a.Archivable = false
		a.Parent = part
		a.WorldCFrame = CFrame.new(head.WorldPosition + Vector3.new(0, RIG_LIFT, 0))
		anchor = a
		holder = a
	end
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "TitleEmbers"
	pe.Archivable = false
	pe.Texture = TitlePainter.TextureId("SoftDot") or "rbxasset://textures/particles/sparkles_main.dds"
	pe.Rate = 10
	pe.Lifetime = NumberRange.new(1.3)
	pe.Speed = NumberRange.new(1.5, 2.5)
	pe.SpreadAngle = Vector2.new(25, 25)
	pe.EmissionDirection = Enum.NormalId.Top
	pe.Drag = 1
	pe.Size = NumberSequence.new(0.08, 0)
	pe.Color = ColorSequence.new(EMBER_HOT, EMBER_COOL)
	pe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.7, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	pe.LightEmission = 1
	pe.LightInfluence = 0
	pe.LockedToPart = false
	pe.Parent = holder
	ctx.State.rig = true
	return function()
		ctx.State.rig = false
		pe:Destroy()
		if anchor then
			anchor:Destroy()
		end
	end
end

return {
	Id = "Inferno",
	Font = Font.new("rbxasset://fonts/families/Bangers.json"),
	SizeClass = "Standard",
	TextScale = 1,
	Tracking = 32 * 0.03,
	PerLetter = true,

	Build = function(ctx)
		local N, S, State = ctx.Name, ctx.S, ctx.State
		local size = S.size
		State.fill = { Stops = STOPS, Rotation = 90, Offset = 0 }
		N:SetFill(State.fill)
		N:SetStroke(size * 0.09, hex("#3a0505"))
		State.glow = { { size * 0.32, hex("#ff6a1a"), 0.1 }, { size * 0.17, hex("#ff8a2a"), 0.18 } }
		N:SetGlow(State.glow)
		N:SetShadow(size * 0.03, size * 0.08, hex("#200000"), 0.55)
		local ls = table.create(N.Count)
		for i = 1, N.Count do
			ls[i] = {}
		end
		-- ignition: charcoal until lit, then a white flash that cools to the gradient while it pops 1.25 -> 1
		N:SetLetters(function(i: number)
			local a = S.t - litAt(i - 1)
			if a >= 0.18 then
				return nil
			end
			local st = ls[i]
			if a < 0 then
				st.fill, st.a, st.s = CHARCOAL, 0.55, 1
			else
				st.fill, st.a, st.s = mix(WHITE, FLASH_TO, a / 0.18), 1, 1 + 0.25 * (1 - a / 0.18)
			end
			return st
		end)
	end,

	Draw = function(ctx, t: number)
		local P, N, S, Sh, State = ctx.P, ctx.Name, ctx.S, ctx.Sh, ctx.State
		local size, row = S.size, S.row
		local W = N.Width
		local n = N.Count
		local allLit = litAt(n - 1) + 0.15
		local breathe = 1 + (0.012 * math.sin(t * 5.1) + 0.008 * math.sin(t * 8.7)) * clamp01(t - allLit)
		P:Push(0, 0, breathe, breathe)

		-- flame licks behind the top edge
		local fl = if row then 2 else 5
		for i = 0, fl - 1 do
			local fx = -W / 2 + ((i + 0.5) / fl) * W + (hash(61, i) - 0.5) * size * 0.3
			local ci = math.min(n - 1, math.max(0, math.floor(((fx + W / 2) / W) * n)))
			local g = clamp01((t - litAt(ci)) / 0.3)
			if g > 0 then
				local H = size * (if row then 0.55 else 0.75 + 0.35 * hash(62, i))
				local h = H * g * (0.72 + 0.18 * math.sin(t * 13 + i * 1.7) + 0.1 * math.sin(t * 23 + i * 3.1))
				Sh.flame(P, fx, -size * 0.12, h, size * (0.36 + 0.12 * hash(63, i)), math.sin(t * 7 + i * 2) * 0.35, 1, Z_FLAME)
			end
		end

		-- flickering heat gradient + glow, stepped at 15 Hz (each new offset rebuilds every letter's gradient)
		local tq = math.floor(t * RATE) / RATE
		State.fill.Offset = 0.05 * math.sin(tq * 11) + 0.03 * math.sin(tq * 17.3)
		N:SetFill(State.fill)
		State.glow[1][3] = 0.1 + 0.03 * math.sin(tq * 9)
		N:SetGlow(State.glow)
		N:SetTransform(0, 0, breathe, 0, 1)

		-- embers in front (the 3-D Rig replaces them on Full overhead titles)
		if not State.rig then
			TitleMath.eachEvent(t, 64, if row then 0.35 else 0.1, 1.3, 1, function(k, u, age)
				local x = (hash(65, k) - 0.5) * W + math.sin(age * 4 + k) * size * 0.15
				local y = -size * 0.2 - age * size * (if row then 0.9 else 1.8)
				local f = 0.6 + 0.4 * math.sin(age * 30 + k)
				Sh.softDot(P, x, y, size * 0.09, mix(EMBER_HOT, EMBER_COOL, u), (1 - u) * f * 0.8, Z_EMBER)
				Sh.dot(P, x, y, size * 0.028, EMBER_CORE, (1 - u) * f, Z_EMBER + 0.1)
			end, allLit - 0.2)
		end
		P:Pop()
	end,

	Rig = rig,
}
