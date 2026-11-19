--!strict
--[[
	CrateInk — the crate opening drawn with the game's own ink VFX (crate VFX v2, lead, 2026-10-12; user: "redesign the
	opening VFX to make it look even better ... look at all the VFX in the WIP place"). reference/skin_crates/vfx_v2.

	Every moment of a crate show is drawn with ShotVfx through ProjectileRenderer's ink API (the `effects` table
	CrateController builds), the same pieces the shots, the Super Jump, squid mode and the death burst use. Colours go
	in raw: ShotVfx paints them in the measured paint look itself.

	  incoming   the Super Jump landing marker: an ink column + rising teardrops (Field "JumpMarker") and swirl ripples
	  fall       the Super Jump flight: the carrier ink trail (Trails "SuperJump"), teardrops, goo drips
	  land       the Super Jump landing: big pack splat + glob ring racing out + swirl ripple
	  charge     each thump: a pale swirl ring off the lid (DiveRipple) in the climbing tier colour, teardrops,
	             Epic+ a glint on the last thump
	  unlock     (Koi) gold sparks + glint at the latch
	  open       the death goo burst as an upward fountain (GooBursts "CrateOpen", two inks: rarity + crate), the
	             pack's body burst (swirl, splat, sparks, specks) and ink globs, all in the rarity colour
	  hold       Rare+: a rising ink geyser (Field "CrateGeyser" / Legendary+ "CrateGeyserBig"); Epic+: rising
	             specks around the gun (Shimmer); Legendary+: goo fireworks high above (rarity + the crate's ink) + a
             glob ring on the floor
	  collect    a glint + ripple at the opener as the gun reaches them
	  melt/sink  the squid dive: globs falling back into the ink, a pale swirl ring, bubbles

	  CrateInk.crate(effects, spec) -> Effect        one crate's ink, stepped by CrateShow / Styles.Koi with the show's t
	  CrateInk.Effects                                the effects table's shape (ProjectileRenderer's ink API)
	Late start: moments already past at the first Step are skipped; areas (marker, geyser) just run in their window.
]]

local CrateInk = {}

export type Effects = {
	Carry: (key: string, position: Vector3, color: Color3, preset: string) -> (),
	Drop: (key: string) -> (),
	Drip: (position: Vector3, velocity: Vector3, color: Color3, width: number?, style: string?) -> (),
	Splat: (position: Vector3, normal: Vector3, color: Color3, size: number, body: boolean?) -> (),
	Ring: (center: Vector3, radius: number, color: Color3) -> (),
	Spray: (position: Vector3, direction: Vector3, color: Color3, set: string, scale: number?, range: number?) -> (),
	Field: (key: string, position: Vector3, radius: number, color: Color3, preset: string) -> (),
	Globs: (position: Vector3, direction: Vector3, color: Color3, count: number, scale: number?, speed: { number }?, spread: number?, land: boolean?) -> (),
	Goo: (position: Vector3, axis: Vector3?, color: Color3, altColor: Color3?, preset: string, scale: number?, cameraSafe: boolean?) -> (),
}

export type Spec = {
	Key: string, -- unique per crate (session + index)
	Style: string?, -- "Default" | "Koi"
	Floor: Vector3, -- the crate's floor point
	Width: number, -- studs the crate covers across
	Height: number, -- studs from the floor to the top of the closed crate
	Accent: Color3, -- the crate's ink (landing, melt)
	Alt: Color3?, -- the crate's second ink (Koi gold): ripples, the open burst's and fireworks' second strings
	Rarity: Color3, -- the result's colour
	Order: number, -- 1 Common .. 6 Mythic
	Compact: boolean?, -- 5+ crates: only Rare+ get the open fountain and the geyser
	Drop: number, -- marker appears
	Fall: number, -- fall starts
	Land: number,
	Thumps: { number },
	Unlock: number?, -- Koi: the latch flips
	Open: number,
	Collect: number,
	Melt: number, -- the crate starts melting / sinking
	End: number,
	DropHeight: (t: number) -> number, -- the crate's height above its floor while it falls
	Shown: (t: number) -> Color3, -- the seam's tier colour during the charge
	Opener: (() -> Vector3?)?, -- the opener's chest (the gun flies there)
	Latch: (() -> Vector3?)?, -- Koi: the latch's world position
	Forward: Vector3?, -- the crate's front (toward the opener), flat
}

local UP = Vector3.yAxis
local GOLD = Color3.fromHex("#FFC93D")
local WHITE = Color3.fromRGB(255, 255, 255)

CrateInk.Tuning = table.freeze({
	MarkerRadius = 0.6, -- x Width: the landing column's ring
	RippleEvery = 0.3, -- seconds between the marker's swirl ripples
	TrailStep = 1.6, -- studs fallen between two teardrops (the Super Jump's)
	DripStep = 6, -- studs fallen between two goo drips
	EffectScale = 1.15, -- the most a big crate scales its splats, goo and drops (x a 3.4-stud crate): the Koi chest is
	-- 1.9x as wide and its goo came out balloon-sized in the playtest; rings and areas still follow the real width
	LandSplat = 6, -- splat size for a 3.4-stud crate (x Width / 3.4): the Super Jump landing is 6.5
	LandRing = 2.6, -- glob ring radius (x Width / 3.4)
	OpenGooScale = { 0.6, 0.06 }, -- base + per tier (Legendary 0.9: the death burst's size)
	OpenBurst = { 2.6, 0.5 }, -- body-burst size: base + per tier
	OpenGlobs = { 4, 2 }, -- globs: base + per tier
	GeyserRadius = { 0.6, 0.15 }, -- x Width: base + per tier
	ShimmerEvery = 0.3,
	Fireworks = { { 0.35, 8 }, { 0.7, 11.5 } }, -- Legendary+: { seconds after Open, studs above the crate }
	CollectFly = 0.5, -- the gun's flight to the opener (CrateShow / Koi)
})

local T = CrateInk.Tuning

-- One crate's ink: { Step(t, moves) } (moves unused: ShotVfx moves its own parts).
function CrateInk.crate(effects: Effects, spec: Spec): { Step: (t: number, moves: any) -> () }
	local key = spec.Key
	local width = spec.Width
	local k = width / 3.4 -- geometry: rings, areas
	local kc = math.min(k, T.EffectScale) -- sizes: splats, goo, globs, drops
	local floor = spec.Floor + Vector3.new(0, 0.06, 0)
	local top = spec.Floor + Vector3.new(0, spec.Height + 0.3, 0)
	local order = spec.Order
	local koi = spec.Style == "Koi"
	local alt = spec.Alt
	local big = order >= 5
	local fountain = order >= 3 or not spec.Compact
	local lastT: number? = nil
	local nextRipple = spec.Drop
	local fallenTrail, fallenDrip = 0, 0
	local lastHeight: number? = nil
	local carrying = false
	local nextShimmer = spec.Open + 0.2
	local shots: { { At: number, Fire: () -> () } } = {}

	local function at(time: number, fire: () -> ())
		table.insert(shots, { At = time, Fire = fire })
	end
	local function safe(fn: (...any) -> (), ...: any)
		pcall(fn, ...)
	end

	-- land: the Super Jump landing
	at(spec.Land, function()
		safe(effects.Splat, floor, UP, spec.Accent, T.LandSplat * kc)
		safe(effects.Ring, floor, T.LandRing * k, spec.Accent)
		safe(effects.Spray, floor, UP, alt or spec.Accent, "JumpRipple", 1.3 * kc)
	end)
	-- charge: a ring off the lid on every thump, in the tier the seam shows
	for i, thump in spec.Thumps do
		at(thump, function()
			local shown = spec.Shown(thump + 0.01)
			safe(effects.Spray, top, UP, shown, "DiveRipple", 0.85 * k)
			if i >= 2 then
				safe(effects.Spray, top, UP, shown, "Drops", 0.7 * kc)
			end
			if i == #spec.Thumps and order >= 4 then
				safe(effects.Spray, top, UP, spec.Rarity, "Glint", 1.1 * kc)
			end
		end)
	end
	-- unlock (Koi): the latch snaps down in a spray of gold
	if spec.Unlock ~= nil and spec.Latch ~= nil and spec.Unlock < spec.Open then
		at(spec.Unlock, function()
			local latch = spec.Latch and spec.Latch()
			if latch ~= nil then
				local out = spec.Forward or UP
				safe(effects.Spray, latch, out, GOLD, "Sparks", 0.7 * kc)
				safe(effects.Spray, latch, out, GOLD, "Glint", 0.7 * kc)
			end
		end)
	end
	-- open: the goo fountain + the pack's body burst + globs, rarity colour
	at(spec.Open, function()
		if fountain then
			safe(effects.Goo, top, UP, spec.Rarity, alt or spec.Accent, "CrateOpen", (T.OpenGooScale[1] + T.OpenGooScale[2] * order) * math.max(kc, 0.75))
		end
		safe(effects.Splat, top, UP, spec.Rarity, (T.OpenBurst[1] + T.OpenBurst[2] * order) * kc, true)
		safe(effects.Globs, top, UP, spec.Rarity, T.OpenGlobs[1] + T.OpenGlobs[2] * order, kc)
		if big then
			safe(effects.Ring, floor, 4.5 * k, spec.Rarity)
		end
	end)
	-- Legendary+: goo fireworks high above the crate, in the rarity and the crate's ink
	if big and fountain then
		for _, shot in T.Fireworks do
			at(spec.Open + shot[1], function()
				safe(effects.Goo, top + Vector3.new(0, shot[2] * math.max(kc, 0.8), 0), nil, spec.Rarity, alt or spec.Accent, "CrateFirework", math.max(kc, 0.8))
			end)
		end
	end
	-- collect: a glint where the gun reaches the opener
	at(spec.Collect + T.CollectFly, function()
		local chest = spec.Opener and spec.Opener()
		if chest ~= nil then
			safe(effects.Spray, chest, UP, spec.Rarity, "Glint", 0.9)
			safe(effects.Spray, chest - Vector3.new(0, 3, 0), UP, spec.Rarity, "JumpRipple", 0.8)
		end
	end)
	-- melt / sink: the squid dive
	at(spec.Melt, function()
		safe(effects.Globs, floor + Vector3.new(0, 0.4, 0), UP, spec.Accent, if koi then 12 else 9, kc, nil, nil, true)
		safe(effects.Spray, floor, UP, alt or spec.Accent, "DiveRipple", 1.25 * k)
		safe(effects.Spray, floor, UP, spec.Accent, "Bubbles", 1.1 * kc)
	end)
	if koi then
		at(spec.Melt + 0.22, function()
			safe(effects.Spray, floor, UP, spec.Accent, "DiveRipple", 1.6 * k)
		end)
		at(spec.Melt + 0.44, function()
			safe(effects.Spray, floor, UP, alt or WHITE, "JumpRipple", 1.9 * k)
		end)
	end
	table.sort(shots, function(a, b)
		return a.At < b.At
	end)

	local geyserPreset = if big then "CrateGeyserBig" else "CrateGeyser"
	local geyserRadius = width * (T.GeyserRadius[1] + T.GeyserRadius[2] * order)

	local function step(t: number, _moves: any)
		local first = lastT == nil
		local from = lastT or t
		lastT = t
		-- one-shots crossed since the last Step (none on a late first Step)
		if not first then
			for _, shot in shots do
				if shot.At > from and shot.At <= t then
					shot.Fire()
				end
			end
		end
		-- incoming: the Super Jump marker column + ripples
		if t >= spec.Drop and t < spec.Land then
			safe(effects.Field, key .. ":Marker", floor, T.MarkerRadius * width, spec.Accent, "JumpMarker")
			if t >= nextRipple then
				nextRipple = t + T.RippleEvery
				safe(effects.Spray, floor, UP, spec.Accent, "JumpRipple", 0.9 * k)
			end
		end
		-- fall: the Super Jump flight trail, teardrops and goo drips
		if t >= spec.Fall and t < spec.Land then
			local height = spec.DropHeight(t)
			local position = spec.Floor + Vector3.new(0, height + spec.Height * 0.5, 0)
			safe(effects.Carry, key .. ":Trail", position, spec.Accent, "SuperJump")
			carrying = true
			if lastHeight ~= nil then
				local fallen = math.max(0, lastHeight - height)
				fallenTrail += fallen
				fallenDrip += fallen
				if fallenTrail >= T.TrailStep then
					fallenTrail = 0
					safe(effects.Spray, position, UP, spec.Accent, "JumpTrail", math.max(kc, 0.8))
				end
				if fallenDrip >= T.DripStep then
					fallenDrip = 0
					safe(effects.Drip, position, Vector3.new(0, -30, 0), spec.Accent, 1, "JumpGoo")
				end
			end
			lastHeight = height
		elseif carrying and t >= spec.Land then
			carrying = false
			safe(effects.Drop, key .. ":Trail")
		end
		-- hold: the rarity geyser (Rare+) and the shimmer around the gun (Epic+)
		if order >= 3 and fountain and t >= spec.Open + 0.05 and t < spec.Collect then
			safe(effects.Field, key .. ":Geyser", floor, geyserRadius, spec.Rarity, geyserPreset)
		end
		if order >= 4 and fountain and t >= nextShimmer and t < spec.Collect then
			nextShimmer = t + T.ShimmerEvery
			safe(effects.Spray, top + Vector3.new(0, 2.6, 0), UP, spec.Rarity, "Shimmer", math.max(kc, 0.8))
		end
		if t >= spec.End and carrying then
			carrying = false
			safe(effects.Drop, key .. ":Trail")
		end
	end
	return { Step = step }
end

-- Builds the effects table from ProjectileRenderer's ink API (CrateController); every call is pcall'd by the user.
function CrateInk.fromRenderer(renderer: any): Effects
	return {
		Carry = function(key, position, color, preset)
			renderer:CarryInk(key, position, color, preset)
		end,
		Drop = function(key)
			renderer:DropInk(key)
		end,
		Drip = function(position, velocity, color, width, style)
			renderer:DripInk(position, velocity, color, width, style)
		end,
		Splat = function(position, normal, color, size, body)
			renderer:PlayInkSplat(position, normal, color, size, body)
		end,
		Ring = function(center, radius, color)
			renderer:PlayInkRing(center, radius, color)
		end,
		Spray = function(position, direction, color, set, scale, range)
			renderer:PlayInkSet(position, direction, color, set, scale, range)
		end,
		Field = function(key, position, radius, color, preset)
			renderer:FieldInk(key, position, radius, color, preset)
		end,
		Globs = function(position, direction, color, count, scale, speed, spread, land)
			renderer:PlayInkGlobs(position, direction, color, count, scale, speed, spread, land)
		end,
		Goo = function(position, axis, color, altColor, preset, scale, cameraSafe)
			renderer:PlayInkGoo(position, axis, color, altColor, preset, scale, cameraSafe)
		end,
	}
end

return table.freeze(CrateInk)
