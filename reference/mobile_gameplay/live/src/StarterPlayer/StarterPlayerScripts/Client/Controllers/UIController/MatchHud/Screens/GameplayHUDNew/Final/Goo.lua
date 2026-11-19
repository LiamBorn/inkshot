--!strict
--[[
	GameplayHUDNew.Final.Goo (2026-10-21, FinalGameplayHUD build, lead; reference/final_gameplay_hud/build/CONTRACT.md
	"Goo kit API", PLAN.md §2): the goo kit every Final part shares.

	* Curves, pure functions of time, ported from the plan's preview (preview/src/kit.js + final.js), the motion every
	  video shows: land / dry / pop / bump / jelly / wiggleCalm and the easings.
	* The calmed plate motion of the three orange goo plates (the announcement, the ability banner, the "Splatted" coin
	  line; user, 10-21: "Reduce the amount of motion ... make it so that the text moves with the bar"): a gentle pop
	  (x0.7 -> 1.04 -> 1, no turn) and a small wiggle giggle as it lands (x1.02 / x0.96, a 1.6 deg tilt, about 0.6 s),
	  the droplets nudging out from under it, then a dry-away. Apply it to the unit that holds the plate AND its words.
	* Coloured words (D30): team inks, the gold of the numbers that count, the game's rarity looks.
	* Fx: a small particle layer (sprays, drips, sparkles, rings) for the Points splats and the cards. Positions are in
	  the parent's design px; every particle sizes in scale, so it follows the parent's UI scaling.
	* GooFx switch (D26): Screen attribute GooFx = false = the flat look (no sprays, no drips).
]]

local Goo = {}

------------------------------------------------------------------------------------------------
-- Curves
------------------------------------------------------------------------------------------------

local function clamp(x: number, a: number, b: number): number
	return math.max(a, math.min(b, x))
end
local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end
local function outQuart(u: number): number
	return 1 - (1 - u) ^ 4
end
local function outCubic(u: number): number
	return 1 - (1 - u) ^ 3
end
local function outBack(u: number, s: number?): number
	local k = s or 1.70158
	return 1 + (k + 1) * (u - 1) ^ 3 + k * (u - 1) ^ 2
end
local function inOutSine(u: number): number
	return -(math.cos(math.pi * u) - 1) / 2
end
local function u01(t: number, d: number): number
	return clamp(t / d, 0, 1)
end

Goo.clamp = clamp
Goo.lerp = lerp
Goo.outQuart = outQuart
Goo.outCubic = outCubic
Goo.outBack = outBack
Goo.inOutSine = inOutSine
Goo.u01 = u01

export type Preset = { From: number, Peak: number, Hit: number, Settle: number, Turn: number }

Goo.Presets = table.freeze({
	Splat = table.freeze({ From = 0.2, Peak = 1.12, Hit = 0.09, Settle = 0.14, Turn = 24 }),
	Panel = table.freeze({ From = 0.6, Peak = 1.04, Hit = 0.1, Settle = 0.14, Turn = 4 }),
	Stamp = table.freeze({ From = 1.6, Peak = 0.96, Hit = 0.08, Settle = 0.1, Turn = 6 }),
	Dot = table.freeze({ From = 0, Peak = 1.15, Hit = 0.06, Settle = 0.08, Turn = 0 }),
	Wipe = table.freeze({ From = 0.3, Peak = 1.06, Hit = 0.1, Settle = 0.1, Turn = 16 }),
	-- the three orange plates' calm pop (user, 10-21), used with ts 2.2
	PlatePop = table.freeze({ From = 0.7, Peak = 1.04, Hit = 0.08, Settle = 0.12, Turn = 0 }),
})

-- land: a part splats on. Returns scale, rotation (degrees) and alpha. ts = time scale (the preset at 1/ts speed).
function Goo.land(t: number, p: Preset, ts: number?, sign: number?, from: number?): (number, number, number)
	local tp = t / (ts or 4)
	local start = if from ~= nil then from else p.From
	local turn = -p.Turn * (sign or 1)
	if tp <= 0 then
		return start, turn, 0
	end
	local a = clamp(tp / 0.04, 0, 1)
	if tp < p.Hit then
		local u = outQuart(tp / p.Hit)
		return lerp(start, p.Peak, u), turn * (1 - 0.85 * u), a
	end
	local u = outCubic(clamp((tp - p.Hit) / p.Settle, 0, 1))
	return lerp(p.Peak, 1, u), turn * 0.15 * (1 - u), a
end

function Goo.landEnd(p: Preset, ts: number?): number
	return (p.Hit + p.Settle) * (ts or 4)
end

-- dry: a part shrinks 15 % and fades away (ends at 0.16 * ts). Returns scale, alpha.
function Goo.dry(t: number, ts: number?): (number, number)
	local tp = t / (ts or 4)
	if tp <= 0 then
		return 1, 1
	end
	local u = clamp(tp / 0.16, 0, 1)
	u *= u
	return 1 - 0.15 * u, 1 - u
end

function Goo.dryEnd(ts: number?): number
	return 0.16 * (ts or 4)
end

-- pop: from -> peak -> 1 over dur (0.55 of it rising)
function Goo.pop(t: number, dur: number?, from: number?, peak: number?): number
	local d, f, p = dur or 0.3, from or 0, peak or 1.15
	if t <= 0 then
		return f
	end
	local u = t / d
	if u >= 1 then
		return 1
	end
	if u < 0.55 then
		return lerp(f, p, outQuart(u / 0.55))
	end
	return lerp(p, 1, outCubic((u - 0.55) / 0.45))
end

-- bump: 1 -> peak -> 1 over dur
function Goo.bump(t: number, dur: number?, peak: number?): number
	local d, p = dur or 0.28, peak or 1.15
	if t <= 0 or t >= d then
		return 1
	end
	local u = t / d
	if u < 0.3 then
		return lerp(1, p, outQuart(u / 0.3))
	end
	return lerp(p, 1, outCubic((u - 0.3) / 0.7))
end

-- shake: a decaying side-to-side offset (px)
function Goo.shake(t: number, dur: number, amp: number, hz: number?): number
	if t <= 0 or t >= dur then
		return 0
	end
	return amp * (1 - t / dur) * math.sin(2 * math.pi * (hz or 26) * t)
end

-- jelly: a squash that wobbles out (x wide while y short, then back), for splats that take a hit. Returns sx, sy.
function Goo.jelly(t: number, amp: number?, tau: number?, hz: number?): (number, number)
	if t <= 0 or t > 1.6 then
		return 1, 1
	end
	local e = (amp or 0.14) * math.min(1, t / 0.05) * math.exp(-t / (tau or 0.22)) * math.cos(2 * math.pi * (hz or 3.2) * t)
	return 1 + e, 1 - 0.85 * e
end

-- wiggleCalm: the calmed wiggle giggle (user, 10-21): x1.02 / x0.96 with a 1.6 deg tilt, settled in about 0.6 s.
-- Start it at the plate's land time - 0.18. Returns sx, sy, rotDeg.
function Goo.wiggleCalm(t: number): (number, number, number)
	if t <= 0 or t > 1 then
		return 1, 1, 0
	end
	local k = math.exp(-t / 0.2)
	local w = math.sin(2 * math.pi * 4 * t)
	return 1 + 0.02 * k * w, 1 - 0.04 * k * w, 1.6 * math.exp(-t / 0.24) * math.sin(2 * math.pi * 3 * t)
end

export type PlateMotion = { sx: number, sy: number, rot: number, alpha: number }

-- plateMotion: the calmed plate pop + wiggle + dry-away for a plate that appeared `at` seconds ago and started leaving
-- `xt` seconds ago (xt <= 0 while it holds). Apply sx / sy / rot to the unit holding the plate AND its words.
function Goo.plateMotion(at: number, xt: number?): PlateMotion
	local s, _, a = Goo.land(at, Goo.Presets.PlatePop, 2.2, 1)
	local ds, da = 1, 1
	if xt ~= nil and xt > 0 then
		ds, da = Goo.dry(xt, 1.6)
	end
	local wsx, wsy, wr = Goo.wiggleCalm(at - 0.18)
	return { sx = s * ds * wsx, sy = s * ds * wsy, rot = wr, alpha = a * da }
end

-- the dry-away's length for a plate (PlateMotion's xt runs 0 -> this)
Goo.PlateDry = 0.16 * 1.6

-- dropNudge: droplet i (1-5) of a goo plate flicks out from under it as the plate lands. Returns scale (0 = not yet
-- shown) and k (how far it is still pulled in, 0..1): offset = (plate centre - drop centre) * k * 0.3.
function Goo.dropNudge(i: number, at: number): (number, number)
	local dt = at - 0.08 - (i - 1) * 0.03
	if dt <= 0 then
		return 0, 1
	end
	return Goo.pop(dt, 0.22, 0, 1.1), 1 - outCubic(u01(dt, 0.22))
end

-- applyUnit: size + rotate a unit (AnchorPoint 0.5) around its centre. base = the unit's design Size (UDim2).
function Goo.applyUnit(unit: GuiObject, base: UDim2, m: PlateMotion)
	unit.Size = UDim2.new(base.X.Scale * m.sx, base.X.Offset * m.sx, base.Y.Scale * m.sy, base.Y.Offset * m.sy)
	unit.Rotation = m.rot
	if unit:IsA("CanvasGroup") then
		unit.GroupTransparency = 1 - m.alpha
	end
end

------------------------------------------------------------------------------------------------
-- Colours (D30) and text
------------------------------------------------------------------------------------------------

Goo.Gold = Color3.fromRGB(255, 222, 54) -- #FFDE36, the tag counter's streak yellow
Goo.White = Color3.new(1, 1, 1)
Goo.Outline = Color3.fromRGB(10, 10, 18) -- #0A0A12

-- teamInk: the team's ink from the match palette (Store:TeamColor), else lime / pink by side, else white
function Goo.teamInk(store: any, teamId: number?, myTeamId: number?): Color3
	if store ~= nil and teamId ~= nil then
		local ok, color = pcall(function()
			return store:TeamColor(teamId)
		end)
		if ok and typeof(color) == "Color3" then
			return color
		end
	end
	if teamId ~= nil and myTeamId ~= nil then
		return if teamId == myTeamId then Color3.fromRGB(162, 240, 12) else Color3.fromRGB(253, 58, 228)
	end
	return Goo.White
end

-- esc: RichText-safe text
function Goo.esc(text: string): string
	return (text:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"):gsub('"', "&quot;"):gsub("'", "&apos;"))
end

-- rich: an escaped RichText span in a colour (nil = plain)
function Goo.rich(text: string, color: Color3?): string
	if color == nil then
		return Goo.esc(text)
	end
	return string.format('<font color="#%s">%s</font>', color:ToHex(), Goo.esc(text))
end

-- comma: 100460 -> "100,460"
function Goo.comma(n: number): string
	local s = tostring(math.floor(n + 0.5))
	local neg = s:sub(1, 1) == "-"
	if neg then
		s = s:sub(2)
	end
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return (if neg then "-" else "") .. out
end

-- ordinal: 1 -> "1st", 22 -> "22nd"
function Goo.ordinal(n: number): string
	local v = n % 100
	local suffix = "th"
	if v < 11 or v > 13 then
		local d = n % 10
		suffix = if d == 1 then "st" elseif d == 2 then "nd" elseif d == 3 then "rd" else "th"
	end
	return tostring(n) .. suffix
end

-- the game's rarity looks (Shared/Config/ItemRarity: the user's Figma "Rarities", LoadoutSelect 1015:297): the name
-- gradient (bright, deep, bright) and one ink per tier; the Figma values stand in when ItemRarity can't load
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local function itemRarity(): any
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local config = if shared ~= nil then shared:FindFirstChild("Config") else nil
	local module = if config ~= nil then config:FindFirstChild("ItemRarity") else nil
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, value = pcall(require, module)
	return if ok then value else nil
end
local IR: any = itemRarity()

local function seq(a: string, b: string, c: string): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromHex(a)),
		ColorSequenceKeypoint.new(0.5, Color3.fromHex(b)),
		ColorSequenceKeypoint.new(1, Color3.fromHex(c)),
	})
end
local FALLBACK = {
	Common = { Gradient = seq("FFFFFF", "9C9C9C", "E0E0E0"), Ink = Color3.fromRGB(222, 226, 234) },
	Uncommon = { Gradient = seq("70FF91", "00BC2C", "70FF91"), Ink = Color3.fromRGB(62, 232, 102) },
	Rare = { Gradient = seq("6EFFF3", "0095FF", "6EFFF3"), Ink = Color3.fromRGB(44, 170, 255) },
	Epic = { Gradient = seq("FF00EE", "9900FF", "FF00EE"), Ink = Color3.fromRGB(196, 40, 255) },
	Legendary = { Gradient = seq("FFEA00", "FF8000", "FFEA00"), Ink = Color3.fromRGB(255, 176, 0) },
}

export type RarityLook = { Gradient: ColorSequence, Ink: Color3 }

-- rarity: a tier's look ({ Gradient, Ink }); unknown tiers read as Common
function Goo.rarity(tier: string?): RarityLook
	local key = if tier ~= nil and FALLBACK[tier] ~= nil then tier else "Common"
	local gradient = FALLBACK[key].Gradient
	local ink = FALLBACK[key].Ink
	if IR ~= nil then
		-- ItemRarity exports the name gradients as Gradient (NameGradient kept for older copies)
		if type(IR.Gradient) == "table" and typeof(IR.Gradient[key]) == "ColorSequence" then
			gradient = IR.Gradient[key]
		elseif type(IR.NameGradient) == "table" and typeof(IR.NameGradient[key]) == "ColorSequence" then
			gradient = IR.NameGradient[key]
		end
		if type(IR.Color) == "table" and typeof(IR.Color[key]) == "Color3" then
			ink = IR.Color[key]
		end
	end
	return { Gradient = gradient, Ink = ink }
end
Goo.Rarity = setmetatable({}, {
	__index = function(_, tier)
		return Goo.rarity(tier)
	end,
}) :: any

-- enabled: the GooFx switch (D26) on the Screen (default on)
function Goo.enabled(screen: Instance?): boolean
	return screen == nil or screen:GetAttribute("GooFx") ~= false
end

------------------------------------------------------------------------------------------------
-- Fx: sprays, drips, sparkles and rings (the preview's renderFx), pooled Frames in a parent
------------------------------------------------------------------------------------------------

local function rng(seed: number): () -> number
	local s = math.floor(seed) % 2147483647
	if s <= 0 then
		s += 2147483646
	end
	return function(): number
		s = (s * 48271) % 2147483647
		return s / 2147483647
	end
end

export type Drop = { Angle: number, Distance: number, Size: number, Delay: number, Hold: number }

-- drops: a spray of droplets thrown out from a centre (InkSplat.drops)
function Goo.drops(count: number, o: any?, seed: number?): { Drop }
	local opts = o or {}
	local nextRandom = rng(seed or 1)
	local arc = opts.Arc or 2 * math.pi
	local full = arc >= 2 * math.pi - 1e-6
	local span = arc / math.max(count, 1)
	local first = if full then nextRandom() * span else (opts.Direction or 0) - arc / 2
	local dist = opts.Distance or { 0.15, 0.55 }
	local size = opts.Size or { 12, 26 }
	local hold = opts.Hold or 0.35
	local list = {}
	for i = 1, count do
		table.insert(list, {
			Angle = first + span * (i - 0.5) + (nextRandom() - 0.5) * span * 0.7,
			Distance = lerp(dist[1], dist[2], nextRandom()),
			Size = lerp(size[1], size[2], nextRandom()),
			Delay = nextRandom() * 0.025,
			Hold = hold + nextRandom() * 0.2,
		})
	end
	return list
end

-- drop: one droplet's place at t (nil = gone): x, y, w, h, rotDeg, alpha
function Goo.drop(t: number, d: Drop, radius: number, o: any?, ts: number?): (number?, number, number, number, number, number)
	local opts = o or {}
	local tp = t / (ts or 4) - d.Delay
	local fadeTime = opts.Fade or 0.3
	if tp <= 0 or tp >= d.Hold + fadeTime then
		return nil, 0, 0, 0, 0, 0
	end
	local slow = math.exp(-(opts.Drag or 14) * tp)
	local r = radius * ((if opts.Start == nil then 0.9 else opts.Start) + d.Distance * (1 - slow))
	local stretch = 1 + 1.4 * slow
	local grow = if tp < 0.05 then lerp(0.5, 1, tp / 0.05) else 1
	local alpha = 1
	if tp > d.Hold then
		local u = clamp((tp - d.Hold) / fadeTime, 0, 1)
		alpha = 1 - u
		grow *= 1 - 0.5 * u
	end
	return math.cos(d.Angle) * r,
		math.sin(d.Angle) * r * (opts.Squash or 1) + (opts.Gravity or 0) * tp * tp,
		d.Size * grow * stretch,
		(d.Size * grow) / math.sqrt(stretch),
		math.deg(d.Angle),
		alpha
end

local FX_LIFE = 2.5

export type Fx = {
	Parent: GuiObject,
	W: number,
	H: number,
	Seed: number,
	Items: { any },
	Pool: { Frame },
	Spray: (self: Fx, x: number, y: number, count: number, color: Color3, o: any?, now: number) -> (),
	Drip: (self: Fx, x: number, y: number, color: Color3, o: any?, now: number) -> (),
	Sparkle: (self: Fx, x: number, y: number, o: any?, now: number) -> (),
	Ring: (self: Fx, x: number, y: number, color: Color3, o: any?, now: number) -> (),
	Step: (self: Fx, now: number) -> (),
	Clear: (self: Fx) -> (),
	Destroy: (self: Fx) -> (),
}

local FxClass = {}
FxClass.__index = FxClass

-- Fx.new(parent, designW, designH): positions are design px from the parent's top-left; designW / H = the parent's size
-- in design px (its particles size in scale, so they follow the parent's scaling)
function Goo.newFx(parent: GuiObject, designW: number, designH: number): Fx
	local self = setmetatable({
		Parent = parent,
		W = math.max(designW, 1),
		H = math.max(designH, 1),
		Seed = 1,
		Items = {},
		Pool = {},
	}, FxClass)
	return (self :: any) :: Fx
end

local function blob(self: any): Frame
	local f = table.remove(self.Pool)
	if f == nil then
		local frame = Instance.new("Frame")
		frame.Name = "GooFx"
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.BorderSizePixel = 0
		frame.ZIndex = 20
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = frame
		local stroke = Instance.new("UIStroke")
		stroke.Name = "Edge"
		stroke.Color = Goo.Outline
		stroke.Thickness = 1.4
		stroke.Parent = frame
		f = frame
	end
	local frame = f :: Frame
	frame.Visible = false
	frame.Parent = self.Parent
	return frame
end

local function place(self: any, frame: Frame, x: number, y: number, w: number, h: number, rot: number)
	frame.Position = UDim2.fromScale(x / self.W, y / self.H)
	frame.Size = UDim2.fromScale(w / self.W, h / self.H)
	frame.Rotation = rot
end

function FxClass.Spray(self: any, x: number, y: number, count: number, color: Color3, o: any?, now: number)
	local opts = o or {}
	self.Seed += 1
	local list = Goo.drops(count, {
		Distance = opts.dist or { 0.5, 1.1 },
		Size = opts.size or { 6, 12 },
		Arc = opts.arc,
		Direction = opts.dir,
		Hold = opts.hold or 0.25,
	}, self.Seed * 7919)
	for _, d in list do
		table.insert(self.Items, {
			Kind = "drop",
			At = now,
			X = x,
			Y = y,
			D = d,
			Radius = opts.radius or 40,
			Color = color,
			Gravity = if opts.gravity == nil then 520 else opts.gravity,
			Ts = opts.ts or 1.6,
			Frame = blob(self),
		})
	end
end

function FxClass.Drip(self: any, x: number, y: number, color: Color3, o: any?, now: number)
	local opts = o or {}
	self.Seed += 1
	local r = rng(self.Seed * 104729)
	table.insert(self.Items, {
		Kind = "drip",
		At = now + (opts.delay or 0),
		X = x,
		Y = y,
		Color = color,
		Len = opts.len or (10 + 6 * r()),
		R = opts.r or (4 + 2 * r()),
		Fall = opts.fall or (0.32 + 0.1 * r()),
		Frame = blob(self),
	})
end

function FxClass.Sparkle(self: any, x: number, y: number, o: any?, now: number)
	local opts = o or {}
	local a, b = blob(self), blob(self)
	for _, f in { a, b } do
		f.BackgroundColor3 = Goo.White
		local edge = f:FindFirstChild("Edge") :: UIStroke?
		if edge then
			edge.Enabled = false
		end
	end
	table.insert(self.Items, { Kind = "spark", At = now + (opts.delay or 0), X = x, Y = y, Size = opts.size or 14, Frame = a, Frame2 = b })
end

function FxClass.Ring(self: any, x: number, y: number, color: Color3, o: any?, now: number)
	local opts = o or {}
	local f = blob(self)
	f.BackgroundTransparency = 1
	local edge = f:FindFirstChild("Edge") :: UIStroke?
	if edge then
		edge.Color = color
		edge.Thickness = opts.w or 5
	end
	table.insert(self.Items, {
		Kind = "ring",
		At = now + (opts.delay or 0),
		X = x,
		Y = y,
		Color = color,
		R0 = opts.r0 or 20,
		R1 = opts.r1 or 60,
		Dur = opts.dur or 0.4,
		W = opts.w or 5,
		Frame = f,
	})
end

local function release(self: any, item: any)
	for _, key in { "Frame", "Frame2" } do
		local f = item[key]
		if f ~= nil then
			f.Visible = false
			f.BackgroundTransparency = 0
			f.Rotation = 0
			local edge = f:FindFirstChild("Edge") :: UIStroke?
			if edge then
				edge.Enabled = true
				edge.Color = Goo.Outline
				edge.Thickness = 1.4
				edge.Transparency = 0
			end
			table.insert(self.Pool, f)
		end
	end
end

function FxClass.Step(self: any, now: number)
	local keep = {}
	for _, p in self.Items do
		local t = now - p.At
		local alive = t < FX_LIFE
		if alive and t >= 0 then
			local f: Frame = p.Frame
			if p.Kind == "drop" then
				local x, y, w, h, rot, a = Goo.drop(t, p.D, p.Radius, { Drag = 9, Start = 0.3, Fade = 0.25 }, p.Ts)
				if x == nil and t / p.Ts <= p.D.Delay then
					-- (2026-10-27, polish build) not started yet: keep it, hidden. Goo.drop also answers nil before a droplet's
					-- start delay, so a Step in the frame of its Spray threw every droplet away (the Points splats' S2 spray
					-- never showed in game).
					f.Visible = false
				elseif x == nil then
					alive = false
				else
					place(self, f, p.X + (x :: number), p.Y + y + p.Gravity * t * t * 0.5, w, h, rot)
					f.BackgroundColor3 = p.Color
					f.BackgroundTransparency = 1 - a
					local edge = f:FindFirstChild("Edge") :: UIStroke?
					if edge then
						edge.Transparency = 1 - a
					end
					f.Visible = true
				end
			elseif p.Kind == "drip" then
				local grow = 0.28
				f.BackgroundColor3 = p.Color
				if t < grow then
					local u = outCubic(t / grow)
					local r = p.R * (0.5 + 0.5 * u)
					place(self, f, p.X, p.Y + p.Len * u * 0.5, r * 2, p.Len * u + r, 0)
					f.Visible = true
				else
					local ft = t - grow
					if ft > p.Fall + 0.2 then
						alive = false
					else
						local yy = p.Y + p.Len + 40 * ft + 900 * ft * ft
						local a = if ft < p.Fall then 1 else 1 - (ft - p.Fall) / 0.2
						local st = 1 + math.min(1.2, ft * 3)
						place(self, f, p.X, yy, 2 * p.R / math.sqrt(st), 2 * p.R * st, 0)
						f.BackgroundTransparency = 1 - a
						f.Visible = true
					end
				end
			elseif p.Kind == "spark" then
				local u = t / 0.45
				if u >= 1 then
					alive = false
				else
					local k = p.Size * math.sin(math.pi * u)
					local rot = 40 * u
					for i, frame in { f, p.Frame2 } do
						place(self, frame, p.X, p.Y, k * 2, k * 0.32, rot + (i - 1) * 90)
						frame.BackgroundTransparency = u * 0.4
						frame.Visible = k > 0.3
					end
				end
			elseif p.Kind == "ring" then
				local u = t / p.Dur
				if u >= 1 then
					alive = false
				else
					local r = lerp(p.R0, p.R1, outCubic(u))
					place(self, f, p.X, p.Y, r * 2, r * 2, 0)
					local edge = f:FindFirstChild("Edge") :: UIStroke?
					if edge then
						edge.Thickness = p.W * (1 - 0.6 * u)
						edge.Transparency = 1 - 0.95 * (1 - u * u)
					end
					f.Visible = true
				end
			end
		end
		if alive then
			table.insert(keep, p)
		else
			release(self, p)
		end
	end
	self.Items = keep
end

function FxClass.Clear(self: any)
	for _, p in self.Items do
		release(self, p)
	end
	self.Items = {}
end

function FxClass.Destroy(self: any)
	self:Clear()
	for _, f in self.Pool do
		f:Destroy()
	end
	self.Pool = {}
end

return Goo
