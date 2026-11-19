"""Polish fix round 1: the exact-string edits for MapCamera (the same old/new pairs go to multi_edit).
python3 edits_mapcamera.py -> work/MapCamera.lua + edits/MapCamera.json"""
import json, os
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, 'before', 'MapCamera.lua'), encoding='utf-8').read()
E = []

E.append(("""	    (motion v2 polish; motion_v2/CHANGES.md "Polish") blend's crane (Crane.Path "Turn") turns the camera once,
	    smoothly, from the gameplay camera's heading / pitch / roll to the stage pose's (craneWeight: smoothstep of the
	    open factor, peaking at half the cubic ease's rate), the heading the short way round and, mid-crane, the way it
	    started (the turn blend returns, fed back by MapController): facing the own base no longer flips the view in one
	    frame, and the tray's roll arrives with the rest (no late twist). The mouse / stick target moves at most""",
"""	    (motion v2 polish; motion_v2/CHANGES.md "Polish" + "Polish fix round 1") blend's crane (Crane.Path "Arc") keeps
	    the look-at crane's framing (the look point slides from Crane.Ahead studs in front of the gameplay view to the
	    stage's, so the stage stays in view as the lens climbs) but takes that look point ROUND the lens: its heading
	    turns from the gameplay camera's to the stage pose's, the short way round and, mid-crane, the way it started (the
	    turn blend returns, fed back by MapController), so facing the own base no longer flips the view in one frame; a
	    big turn leads less, down to craneWeight's smoothstep (Crane.BigTurn..FullTurn); the lens, the look's height and
	    distance, the roll and the field of view run on craneEase (smootherstep of the open factor: they start and stop
	    without a jolt) and the tray's roll arrives with the rest (no late twist). closeTurn / flightTurn seed the way
	    round for the Super Jump's launch, whose flight camera swings toward the landing while the crane closes (it spun
	    the long way). The mouse / stick target moves at most"""))

E.append(("""	-- (motion v2 polish) blend's path: "Turn" = one smooth turn from the gameplay heading / pitch / roll to the stage
	-- pose's; "LookAt" (V1 / Lean) = the look point sliding from LookAhead in front of the gameplay view, as before
	Path = if LEAN_STYLE or V1_TUNING then "LookAt" else "Turn",
})""",
"""	-- (motion v2 polish, fix round 1) blend's path: "Arc" = the look point sliding from Ahead studs in front of the
	-- gameplay view to the stage's (the stage stays framed as the lens climbs), taken round the lens (no flip), on
	-- craneEase; "LookAt" (V1 / Lean) = the look point sliding from LookAhead in front of the gameplay view, as before.
	-- (The polish build's "Turn", a plain heading / pitch / roll blend, lost the stage mid-crane.)
	Path = if LEAN_STYLE or V1_TUNING then "LookAt" else "Arc",
	-- (fix round 1, "Arc" only) studs ahead of the gameplay view the look point's height and distance start from
	-- (LookAhead's 48 tips the view down hard as the lens starts climbing), farther when the view would otherwise tip
	-- down more than TipMax radians per unit of crane at its start (a gameplay view looking up, a big stage); its
	-- heading leads the crane as the look-at crane's would from LeadFrom studs (the stage look's flat length over
	-- that), at most LeadMax; a turn from BigTurn radians leads less, down to craneWeight's plain smoothstep at FullTurn
	-- (a half-turn swings round evenly)
	Ahead = 150,
	TipMax = 4,
	LeadFrom = 96,
	LeadMax = 4,
	BigTurn = math.rad(60),
	FullTurn = math.pi,
})"""))

E.append(("""--[[
	(motion v2 polish) How far the "Turn" crane's rotation has turned at eased open factor `e` (0..1): smoothstep of the
	open factor behind MapCursor.ease's cubic (its inverse), so the turn starts and stops with the crane but peaks at
	half the cubic's rate (1.5 instead of 3 per unit of open factor). 0 at 0, 1 at 1; NaN reads as 0.
]]""",
"""--[[
	(motion v2 polish) Smoothstep of the open factor behind MapCursor.ease's cubic (its inverse) at eased open factor `e`
	(0..1): it starts and stops with the map but peaks at half the cubic's rate (1.5 instead of 3 per unit of open
	factor). (fix round 1) The "Arc" crane's heading for a big turn (a half-turn swings round evenly). 0 at 0, 1 at 1;
	NaN reads as 0.
]]"""))

E.append(("""	return k * k * (3 - 2 * k)
end

--[[
	(motion v2 polish) Crane.Path "Turn" (V2). The lens travels as before (position lerped, its height ahead of the
	travel, the field of view lerped). The rotation turns once, smoothly, from the gameplay camera's heading / pitch /
	roll (ToEulerAnglesYXZ) to the stage pose's by craneWeight(t): the heading the short way round, or, while the crane
	moves, the way `turn` (the heading turn the last frame took) says, so a stage heading that wobbles across the
	half-turn (the tray's bank, the settle orbit, a turning gameplay camera) never flips it; the ends reset it to the
	short way. There is no look point to pass over, so a camera facing the own base swings round (the look-at crane
	flipped up to 155 degrees in one frame there), and the roll arrives with the rest (no second closing at the end).
	Returns the pose, the field of view and the heading turn it took.
]]
local function turnBlend(gameplay: CFrame, gameplayFov: number, stagePose: CFrame, t: number, lens: number, turn: number?): (CFrame, number, number?)
	local fromPitch, fromYaw, fromRoll = gameplay:ToEulerAnglesYXZ()
	local toPitch, toYaw, toRoll = stagePose:ToEulerAnglesYXZ()
	local heading = wrapAngle(toYaw - fromYaw)
	if t <= 0 then
		return gameplay, gameplayFov, heading
	end
	if t >= 1 then
		return stagePose, lens, heading
	end
	if turn ~= nil and turn == turn and math.abs(turn) < math.huge then
		heading += TAU * math.round((turn - heading) / TAU) -- the same way round as the last frame
	end
	local w = MapCamera.craneWeight(t)
	local up = t + RISE * t * (1 - t)
	local from, to = gameplay.Position, stagePose.Position
	local position = Vector3.new(lerp(from.X, to.X, t), lerp(from.Y, to.Y, up), lerp(from.Z, to.Z, t))
	local rotation = CFrame.fromEulerAnglesYXZ(
		lerp(fromPitch, toPitch, w),
		fromYaw + heading * w,
		fromRoll + wrapAngle(toRoll - fromRoll) * w
	)
	return CFrame.new(position) * rotation, lerp(gameplayFov, lens, t), heading
end""",
"""	return k * k * (3 - 2 * k)
end

--[[
	(polish fix round 1) The "Arc" crane's progress at eased open factor `e` (0..1): smootherstep of the open factor
	behind MapCursor.ease's cubic, so the lens, the look's height and distance, the roll and the field of view start and
	stop with no jolt (zero acceleration at both ends; peak 1.875 per unit of open factor). 0 at 0, 1 at 1; NaN reads
	as 0.
]]
function MapCamera.craneEase(e: number): number
	local t = math.clamp(finite(e, 0), 0, 1)
	local k = if t < 0.5 then (t / 4) ^ (1 / 3) else 1 - (2 * (1 - t)) ^ (1 / 3) / 2
	return k * k * k * (k * (6 * k - 15) + 10)
end

--[[
	(polish fix round 1) blend's `turn` for a crane that closes while the gameplay camera itself turns `gameplayTurn`
	radians (yaw sense) by the time the crane is down (the Super Jump's launch: the flight camera swings toward the
	landing): the way round from the stage pose's heading that ends where the gameplay camera will be, so the close
	never spins the long way. A non-finite turn reads as 0 (the short way).
]]
function MapCamera.closeTurn(gameplay: CFrame, stagePose: CFrame, gameplayTurn: number): number
	local _, fromYaw = gameplay:ToEulerAnglesYXZ()
	local _, toYaw = stagePose:ToEulerAnglesYXZ()
	local short = wrapAngle(toYaw - fromYaw)
	return short + TAU * math.round((finite(gameplayTurn, 0) - short) / TAU)
end

--[[
	(polish fix round 1) How far (radians, yaw sense) CameraController's flight camera turns in `seconds`: it damps its
	yaw toward the landing's heading from `from` at `rate` per second, the short way, once the landing is more than
	`minDistance` studs away on the flat (CameraConfig.Flight). 0 otherwise or for non-finite input.
]]
function MapCamera.flightTurn(gameplay: CFrame, from: Vector3, to: Vector3, rate: number, minDistance: number, seconds: number): number
	local dx, dz = to.X - from.X, to.Z - from.Z
	if not (dx * dx + dz * dz > minDistance * minDistance) then
		return 0
	end
	local _, yaw = gameplay:ToEulerAnglesYXZ()
	local share = 1 - math.exp(-math.max(0, finite(rate, 0)) * math.max(0, finite(seconds, 0)))
	return finite(wrapAngle(math.atan2(-dx, -dz) - yaw) * share, 0)
end

--[[
	(motion v2 polish, fix round 1) Crane.Path "Arc" (V2): the look-at crane's framing without its flip. The look point
	slides from Crane.Ahead studs in front of the gameplay view (farther if the view would tip down faster than
	Crane.TipMax at the start) to the stage's look point (its flat distance and height lerped, the lens climbing ahead
	of its travel as before), so the stage stays in view as the lens rises; but it goes ROUND the lens: its heading
	turns from the gameplay camera's (ToEulerAnglesYXZ) to the stage pose's, leading the crane as the look-at crane's
	would from Crane.LeadFrom studs (at most Crane.LeadMax; a turn from Crane.BigTurn leads less, down to craneWeight
	at Crane.FullTurn), the short way round or, while the crane moves, the way `turn` (the heading turn the last frame
	took) says, so a stage heading that wobbles across the half-turn (the tray's bank, the settle orbit, a turning
	gameplay camera) never flips it; the ends reset it to the short way. There is no look point to pass over (the
	look-at crane flipped up to 155 degrees in one frame facing the own base). The lens, the look's height and
	distance, the roll and the field of view run on craneEase(t) (no jolt at either end), and the roll arrives with the
	rest (no second closing). Exact at both ends. Returns the pose, the field of view and the heading turn it took.
]]
local function arcBlend(gameplay: CFrame, gameplayFov: number, stagePose: CFrame, stageLook: Vector3, t: number, lens: number, turn: number?): (CFrame, number, number?)
	local fromPitch, fromYaw, fromRoll = gameplay:ToEulerAnglesYXZ()
	local toPitch, toYaw, toRoll = stagePose:ToEulerAnglesYXZ()
	local heading = wrapAngle(toYaw - fromYaw)
	if t <= 0 then
		return gameplay, gameplayFov, heading
	end
	if t >= 1 then
		return stagePose, lens, heading
	end
	if turn ~= nil and turn == turn and math.abs(turn) < math.huge then
		heading += TAU * math.round((turn - heading) / TAU) -- the same way round as the last frame
	end
	local v = MapCamera.craneEase(t)
	local from, to = gameplay.Position, stagePose.Position
	local look = gameplay.LookVector
	local toLook = stageLook - to
	local lookFlat = math.sqrt(look.X * look.X + look.Z * look.Z)
	local farFlat = math.sqrt(toLook.X * toLook.X + toLook.Z * toLook.Z)
	-- the heading's lead (the look-at crane's own: a far stage look turns the view early), plain smoothstep for a big turn
	local lead = math.clamp(farFlat / math.max(lookFlat * CRANE.LeadFrom, 1e-6), 1, CRANE.LeadMax)
	local big = smooth(CRANE.BigTurn, CRANE.FullTurn, math.abs(heading))
	local along = lerp(v * lead / ((1 - v) + v * lead), MapCamera.craneWeight(t), big)
	-- the look point's flat distance and height from the lens (which climbs RISE ahead of its travel); it starts far
	-- enough ahead that the view tips down at most Crane.TipMax radians per unit of crane at the start
	local tip = math.abs((toLook.Y - (to.Y - from.Y) * RISE) * lookFlat - farFlat * look.Y)
	local ahead = math.max(CRANE.Ahead, tip / CRANE.TipMax)
	local flat = lerp(lookFlat * ahead, farFlat, v)
	local rise = lerp(look.Y * ahead, toLook.Y, v) - (to.Y - from.Y) * RISE * v * (1 - v)
	local pitch = if flat > 1e-6 or math.abs(rise) > 1e-6 then math.atan2(rise, flat) else lerp(fromPitch, toPitch, v)
	local up = v + RISE * v * (1 - v)
	local position = Vector3.new(lerp(from.X, to.X, v), lerp(from.Y, to.Y, up), lerp(from.Z, to.Z, v))
	local rotation = CFrame.fromEulerAnglesYXZ(pitch, fromYaw + heading * along, fromRoll + wrapAngle(toRoll - fromRoll) * v)
	return CFrame.new(position) * rotation, lerp(gameplayFov, lens, v), heading
end"""))

E.append(("""	(motion v2 polish) Crane.Path "Turn" (V2) turns the rotation once instead (turnBlend; `turn` = the heading turn the
	last frame returned, nil to start the short way; the third return is this frame's); "LookAt" (V1 / Lean) is the
	look-point crane above, unchanged (no third return).""",
"""	(motion v2 polish, fix round 1) Crane.Path "Arc" (V2) takes the look point round the lens instead (arcBlend; `turn`
	= the heading turn the last frame returned, nil to start the short way; the third return is this frame's); "LookAt"
	(V1 / Lean) is the look-point crane above, unchanged (no third return)."""))

E.append(("""	if CRANE.Path == "Turn" then
		return turnBlend(gameplay, gameplayFov, stagePose, finite(t, 0), lens, turn)
	end""",
"""	if CRANE.Path == "Arc" then
		return arcBlend(gameplay, gameplayFov, stagePose, stageLook, finite(t, 0), lens, turn)
	end"""))

E.append(("""	-- (polish: V2 takes the "Turn" path; V1 / Lean have no bank, so no roll to carry here)""",
"""	-- (polish: V2 takes the "Arc" path; V1 / Lean have no bank, so no roll to carry here)"""))

out = src
for old, new in E:
    assert out.count(old) == 1, old[:80]
    out = out.replace(old, new)
os.makedirs(os.path.join(HERE, 'work'), exist_ok=True)
os.makedirs(os.path.join(HERE, 'edits'), exist_ok=True)
open(os.path.join(HERE, 'work', 'MapCamera.lua'), 'w', encoding='utf-8').write(out)
json.dump([{'old_string': o, 'new_string': n} for o, n in E], open(os.path.join(HERE, 'edits', 'MapCamera.json'), 'w'), indent=1)
h = 0
for b in out.encode('utf-8'):
    h = (h * 31 + b) % 4294967296
print('work/MapCamera.lua', len(out.encode('utf-8')), h)
