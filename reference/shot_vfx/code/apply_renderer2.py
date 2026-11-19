# Stage 2 (all guns and utilities, 2026-10-08) on top of apply_renderer.py's output:
#   python3 -I apply_renderer2.py <in.lua> <out.lua>   (every anchor must match exactly once)
import sys

s = open(sys.argv[1]).read()


def rep(old, new, count=1):
    global s
    n = s.count(old)
    if n != count:
        raise SystemExit("anchor count %d != %d for:\n%s" % (n, count, old[:300]))
    s = s.replace(old, new)


# --- header
rep("""	:PlayBeam draws the charger shot as a fading ribbon in the trail's style. Same API, same pooling.
]]""", """	:PlayBeam draws the charger shot as a fading ribbon in the trail's style. Same API, same pooling.
	(all guns and utilities, 2026-10-08) every shot plays a muzzle splash where its rounds leave (rounds that
	leave together in a frame, a shotgun's pellets, are one bigger splash; the charger's beam and the rocket a
	bigger one); a charging laser sight grows an ink orb at its muzzle; rockets trail ink and drip; a fireball
	also bursts in ink (the pack's swirl, splat, sparks, specks). Additive API for the utilities
	(SubSpecialController): :CarryInk(key, position, color, preset) / :DropInk(key) (an ink trail following a
	grenade or canister), :DripInk(position, velocity, color, width?), :PlayInkRing(center, radius, color),
	:PlayMuzzle(origin, direction, color, rounds?, scale?).
]]""")

# --- constants / state
rep("""local DRIP = ShotVfxConfig.Drip""", """local DRIP = ShotVfxConfig.Drip
local MUZZLE = ShotVfxConfig.Muzzle
local ORB = ShotVfxConfig.Orb
local MUZZLE_MAX_AGE = 0.3 -- a remote round already this old (fast-forwarded) plays no muzzle splash""")
rep("""-- the combatant hit by the round whose impact is playing (PlayImpact plays the body burst for it)
local impactBody: number? = nil""", """-- the combatant hit by the round whose impact is playing (PlayImpact plays the body burst for it)
local impactBody: number? = nil
-- (all guns) this frame's muzzle splashes, one per shot: rounds leaving together are grouped
type MuzzleShot = { Origin: Vector3, Direction: Vector3, Color: Color3, Rounds: number, Scale: number? }
local muzzleQueue: { MuzzleShot } = {}""")

# --- queue helper, after getVfx
rep("""	vfx = created
	vfxTierAge = 0
	return created
end""", """	vfx = created
	vfxTierAge = 0
	return created
end

-- (all guns) a round leaving `origin` along `direction`: grouped with the frame's other rounds of the same shot.
local function queueMuzzle(origin: Vector3, direction: Vector3, color: Color3, scale: number?)
	if direction.Magnitude < 1e-3 then
		return
	end
	local unit = direction.Unit
	for _, entry in muzzleQueue do
		if entry.Color == color and (entry.Origin - origin).Magnitude <= MUZZLE.Group then
			entry.Rounds += 1
			entry.Direction += unit
			return
		end
	end
	table.insert(muzzleQueue, { Origin = origin, Direction = unit, Color = color, Rounds = 1, Scale = scale })
end""")

# --- the charge orb on a live laser sight
rep("""			local w = if type(width) == "number" then math.max(width, 0.03) else 0.1
			laser.Part.Size = Vector3.new(w, w, math.max(reach, 0.05))
			laser.Part.Transparency = 0.25
			table.insert(moveParts, laser.Part)
			table.insert(moveCFrames, lineCFrame(origin, origin + unit * reach))""", """			local w = if type(width) == "number" then math.max(width, 0.03) else 0.1
			laser.Part.Size = Vector3.new(w, w, math.max(reach, 0.05))
			laser.Part.Transparency = 0.25
			table.insert(moveParts, laser.Part)
			table.insert(moveCFrames, lineCFrame(origin, origin + unit * reach))
			-- (all guns) ink gathering at the muzzle while it charges (the sight widens with the charge)
			getVfx():Orb("laser:" .. key, origin, w * ORB.SizePerWidth, laser.Part.Color)""")

# --- PlayBeam: the charger's muzzle splash
rep("""	-- (shot VFX) a ribbon in the trail's style: head at the target, thinning and fading, dripping ink
	counters.Beams += 1
	getVfx():Beam(from, to, color, math.max(width, 0.05))""", """	-- (shot VFX) a ribbon in the trail's style: head at the target, thinning and fading, dripping ink
	counters.Beams += 1
	getVfx():Beam(from, to, color, math.max(width, 0.05))
	queueMuzzle(from, to - from, color, MUZZLE.Beam)""")

# --- PlayExplosion: an ink burst with the fireball
rep("""	local size = math.max(radius, 1)
	local k = size / FIREBALL_REFERENCE_RADIUS""", """	local size = math.max(radius, 1)
	local k = size / FIREBALL_REFERENCE_RADIUS
	-- (all guns) the fireball also bursts in ink: the pack's swirl, splat, sparks and specks + globs
	getVfx():Impact(position, Vector3.yAxis, color, size, true)""")

# --- rockets drip too
rep("""		if visual.Drawn and visual.Rocket == nil then""", """		if visual.Drawn then""")

# --- rockets: an ink trail from the exhaust (and Drawn, so they drip)
rep("""			local rocket = visual.Rocket
			if rocket ~= nil then
				for piece, part in rocket.Parts do
					table.insert(moveParts, part)
					table.insert(moveCFrames, cframe * rocket.Offsets[piece])
				end""", """			local rocket = visual.Rocket
			if rocket ~= nil then
				for piece, part in rocket.Parts do
					table.insert(moveParts, part)
					table.insert(moveCFrames, cframe * rocket.Offsets[piece])
				end
				-- (all guns) an ink trail behind the rocket's exhaust, under its smoke
				visual.Drawn = true
				getVfx():Carry("rocket:" .. visual.Id, (cframe * CFrame.new(0, 0, 0.8)).Position, visual.Color, "Rocket")""")
rep("""	local rocket = visual.Rocket
	if rocket ~= nil then
		visual.Rocket = nil
		releaseRocket(rocket)""", """	local rocket = visual.Rocket
	if rocket ~= nil then
		visual.Rocket = nil
		releaseRocket(rocket)
		getVfx():Drop("rocket:" .. visual.Id)""")

# --- Spawn: every round queues its shot's muzzle splash
rep("""	counters.Spawned += 1
	-- Fast-forward remote rounds that already flew for `Age` seconds (a launch delay is spent first).""", """	counters.Spawned += 1
	-- (all guns) the shot's muzzle splash (skipped for remote rounds that arrive long after they left)
	if not (type(options.Age) == "number" and options.Age > MUZZLE_MAX_AGE) then
		queueMuzzle(origin, velocity, color, if rocket ~= nil then MUZZLE.Rocket else nil)
	end
	-- Fast-forward remote rounds that already flew for `Age` seconds (a launch delay is spent first).""")

# --- the frame: flush the muzzle queue before the VFX step
rep("""		local effects = getVfx()
		vfxTierAge += dt
		if vfxTierAge >= ShotVfxConfig.TierRefresh then
			vfxTierAge = 0
			effects:SetTier(graphicsTier())
		end
		effects:Step(dt, moveParts, moveCFrames)""", """		local effects = getVfx()
		vfxTierAge += dt
		if vfxTierAge >= ShotVfxConfig.TierRefresh then
			vfxTierAge = 0
			effects:SetTier(graphicsTier())
		end
		for _, shot in muzzleQueue do
			effects:Muzzle(shot.Origin, shot.Direction, shot.Color, shot.Rounds, shot.Scale)
		end
		table.clear(muzzleQueue)
		effects:Step(dt, moveParts, moveCFrames)""")

# --- Clear drops the queue
rep("""	local current = vfx
	if current ~= nil then
		current:Clear()
	end
	for key, laser in lasers do""", """	local current = vfx
	if current ~= nil then
		current:Clear()
	end
	table.clear(muzzleQueue)
	for key, laser in lasers do""")

# --- the utilities' API, before GetStats
rep("""function ProjectileRenderer:GetStats(): Stats""", """------------------------------------------------------------------------------------------------
-- (all guns and utilities, 2026-10-08) ink effects for SubSpecialController's grenades and specials
------------------------------------------------------------------------------------------------

-- An ink trail following `key` at `position` (call every frame while it flies); preset = ShotVfxConfig.Trails.
function ProjectileRenderer:CarryInk(key: string, position: Vector3, color: Color3, preset: string)
	if type(key) ~= "string" or typeof(position) ~= "Vector3" or typeof(color) ~= "Color3" or type(preset) ~= "string" then
		error("ProjectileRenderer:CarryInk: expected (string, Vector3, Color3, string)", 2)
	end
	getVfx():Carry(key, position, color, preset)
end

-- `key` landed / exploded / went: its trail fades out where it was.
function ProjectileRenderer:DropInk(key: string)
	if type(key) ~= "string" then
		error("ProjectileRenderer:DropInk: expected (string)", 2)
	end
	getVfx():Drop(key)
end

-- An ink-mesh drip falling off something flying at `position` with `velocity`.
function ProjectileRenderer:DripInk(position: Vector3, velocity: Vector3, color: Color3, width: number?)
	if typeof(position) ~= "Vector3" or typeof(velocity) ~= "Vector3" or typeof(color) ~= "Color3" then
		error("ProjectileRenderer:DripInk: expected (Vector3, Vector3, Color3, number?)", 2)
	end
	getVfx():Drip(position, velocity, color, if type(width) == "number" then width else ShotVfxConfig.ThrownDrip.Width)
end

-- A ring of ink-mesh globs bursting out along the ground (Tidal Slam).
function ProjectileRenderer:PlayInkRing(center: Vector3, radius: number, color: Color3)
	if typeof(center) ~= "Vector3" or type(radius) ~= "number" or typeof(color) ~= "Color3" then
		error("ProjectileRenderer:PlayInkRing: expected (Vector3, number, Color3)", 2)
	end
	getVfx():Ring(center, radius, color)
end

-- A muzzle splash of `rounds` rounds leaving `origin` along `direction` (played with the frame's others).
function ProjectileRenderer:PlayMuzzle(origin: Vector3, direction: Vector3, color: Color3, rounds: number?, scale: number?)
	if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" or typeof(color) ~= "Color3" then
		error("ProjectileRenderer:PlayMuzzle: expected (Vector3, Vector3, Color3, number?, number?)", 2)
	end
	for _ = 1, math.max(1, math.floor(if type(rounds) == "number" then rounds else 1)) do
		queueMuzzle(origin, direction, color, scale)
	end
end

function ProjectileRenderer:GetStats(): Stats""")

open(sys.argv[2], "w").write(s)
print("patched", len(s))
