--!strict
--[[
	MatchHud.Models.Top3Stage — the Top 3 show's 3D stage maths (Top 3 build, t3-stage, 2026-10-21;
	reference/top3_show/PLAN.md §5 / §9 / §10, build/CONTRACT.md "Spot space" and "Stage"). Pure: no services, no
	Instances, nothing yields. MatchEndShow drives it when RoundEnd enters the line-up with Style "Top3"
	(MatchEndConfig.LineupStyle); the numbers come from MatchEndConfig.Top3.

	Spot space: a spot is a CFrame whose Position is the 1st's feet on the floor and whose flattened LookVector F is the
	way the three face (toward the camera); right = Y x F (screen right as the camera sees it). A spot-space point
	(x, y, z) is the world point Position + right * x + Y * y + F * z. The END camera stands at (Side, Height, Back)
	and looks along -F, Pitch degrees down, FOV Fov (vertical) (MatchEndConfig.Top3.Camera).

	  Top3Stage.axes(spot) -> (Vector3, Vector3)      F and right (horizontal units)
	  Top3Stage.frame(spot) -> CFrame                  the spot frame: X = right, Y = up, Z = F (its LookVector is -F)
	  Top3Stage.toWorld(spot, x, y, z) -> Vector3
	  Top3Stage.endCamera(spot, camera) -> CFrame      the camera's end pose
	  Top3Stage.cameraAt(spot, camera, l, options?) -> (CFrame, number)
	      the camera and its FOV at part time l: the push-in from the start pose (StartBack farther, StartUp higher,
	      StartOrbit degrees round, StartFov, StartPitch more pitch) to the end pose over PushTime, eased in-out (C1),
	      then the drift, DriftDegrees round the spot at DriftRate rad/s (C2), plus the 1st's landing kick, Kick studs
	      shaking off over KickTime (C3) when options.KickAt is given. options.Reduced: the end pose from the first
	      frame, no drift, no kick. options.Fov: the spot's own end FOV (the start keeps its widening).
	      options.StartScale (0..1): the start offsets brought in (something stands behind the camera)
	  Top3Stage.formation(formations, count, secondSide?, side?) -> { Vector2 }
	      Formation[count] (X = screen right, Y = spot Z toward the camera); SecondSide "Left" swaps the 2nd and the
	      3rd (two players: mirrored round the camera's line, `side`)
	  Top3Stage.designCards(points, camera, viewport, fov?) -> { Vector2 }
	      where those stand points show from the end camera (viewport px): the card points when the screen gives none.
	      At 16:9 the 3-player formation lands on the Figma frame's plate anchors (within 0.3 px)
	  Top3Stage.times(top3, rank, clipDelay) -> Times  { Marker, Fall, Land, Plate, Clip } in part time l
	  Top3Stage.fall(l, times, height, reduced?) -> (Phase, number)
	      "Hidden" before the fall, "Falling" (studs above the floor: height * (1 - u^2), accelerating), "Landed".
	      Reduced: no fall (hidden until the landing)
	  Top3Stage.clipAt(clips, start, l, lengths, overlap) -> (string, number, number?)
	      the rank clip at l: its name (an emote kind, "Inspect", or "None" = gun-ready), the seconds into it, and the
	      part time the gun-ready hold began (nil while a clip plays or before the first). Each clip runs its length
	      (lengths[name]; math.huge = a loop that holds to the end); a clip followed by another emote hands over
	      `overlap` s before its end, while it still shows in full (no gun-ready snap between the two)
	  Top3Stage.sway(l, rank, holdFrom, degrees, hz, easeIn) -> number
	      the hold's idle yaw (radians), a phase per rank, eased in over `easeIn` s from holdFrom
	  Top3Stage.landingInk(effects, spec) -> Ink
	      one player's Super Jump ink on the part clock (teleport VFX look, ShotVfxConfig.SuperJump): the landing
	      marker (ink column + swirl ripples) from Marker to Land, the flight trail (teardrops, goo) while it falls, the
	      landing (the big splat, a glob ring racing out, a swirl ripple) at Land. One-shots crossed since the last Step
	      fire; a late first Step skips those already past. spec.Low (low quality): no glob ring, ripples or goo and a
	      smaller splat; Step(l, reduced) with reduced motion draws no flight trail. Ink.Stop() drops a trail still
	      flying
	  Top3Stage.fromRenderer(renderer) -> Effects      the effects table from ProjectileRenderer's ink API
]]

local Lineup = require(script.Parent.Lineup)

local Top3Stage = {}

export type Phase = "Hidden" | "Falling" | "Landed"

export type CameraOptions = {
	Reduced: boolean?,
	Fov: number?, -- the end FOV (default Camera.Fov)
	StartScale: number?, -- 0..1 of the start offsets (default 1)
	KickAt: number?, -- part time of the 1st's landing (nil = no kick)
}

export type Times = {
	Marker: number, -- the landing marker shows
	Fall: number, -- the fall starts (hidden before)
	Land: number,
	Plate: number, -- the screen's plate is revealed
	Clip: number, -- the rank clip starts
}

-- ProjectileRenderer's ink API (Client/Crates/CrateInk's shape); every call is cosmetic and pcall'd here.
export type Effects = {
	Carry: (key: string, position: Vector3, color: Color3, preset: string) -> (),
	Drop: (key: string) -> (),
	Drip: (position: Vector3, velocity: Vector3, color: Color3, width: number?, style: string?) -> (),
	Splat: (position: Vector3, normal: Vector3, color: Color3, size: number, body: boolean?) -> (),
	Ring: (center: Vector3, radius: number, color: Color3) -> (),
	Spray: (position: Vector3, direction: Vector3, color: Color3, set: string, scale: number?, range: number?) -> (),
	Field: (key: string, position: Vector3, radius: number, color: Color3, preset: string) -> (),
}

-- The look's numbers (MatchEndShow fills them from ShotVfxConfig.SuperJump and PlayerConfig.SuperJump).
export type InkTuning = {
	MarkerRadius: number, -- the marker area and the landing's glob ring (studs)
	Field: string, -- ShotVfxConfig.Fields preset under the marker
	PulseEvery: number, -- seconds between two swirl ripples on the marker
	PulseScale: number,
	Trail: string, -- ShotVfxConfig.Trails preset of the flight
	Lift: number, -- studs above the feet the trail follows
	DropsEvery: number, -- studs fallen between two teardrop puffs
	GooEvery: number, -- studs fallen between two goo drips
	GooWidth: number,
	LandSize: number, -- the landing's splat size
	LowLandSize: number, -- ... on low quality (under the big-impact size: no extra globs)
	RippleScale: number, -- the landing's swirl ripple
	Range: number, -- studs from the camera the ink still plays within
}

export type InkSpec = {
	Key: string, -- unique per player and show
	Floor: Vector3, -- the landing point (the feet on the floor)
	Color: Color3, -- the player's team ink
	Times: Times,
	Height: number, -- studs the fall starts above the floor
	Scale: number, -- the 1st's landing is bigger (MatchEndShow.Defaults.BigLanding)
	Low: boolean?,
	Tuning: InkTuning,
}

export type Ink = {
	Step: (l: number, reduced: boolean?) -> (), -- reduced: no fall, so no flight trail
	Stop: () -> (),
}

local UP = Vector3.yAxis
local TAU = 2 * math.pi

local function num(section: any, key: string, fallback: number): number
	local value = if type(section) == "table" then section[key] else nil
	return if type(value) == "number" and value == value then value else fallback
end

local function inOutCubic(u: number): number
	local x = math.clamp(u, 0, 1)
	if x < 0.5 then
		return 4 * x * x * x
	end
	local y = -2 * x + 2
	return 1 - y * y * y / 2
end

function Top3Stage.axes(spot: CFrame): (Vector3, Vector3)
	local look = spot.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	local facing = if flat.Magnitude > 1e-6 then flat.Unit else Vector3.zAxis
	return facing, UP:Cross(facing)
end

function Top3Stage.frame(spot: CFrame): CFrame
	local facing, right = Top3Stage.axes(spot)
	return CFrame.fromMatrix(spot.Position, right, UP, facing)
end

function Top3Stage.toWorld(spot: CFrame, x: number, y: number, z: number): Vector3
	return Top3Stage.frame(spot):PointToWorldSpace(Vector3.new(x, y, z))
end

function Top3Stage.cameraAt(spot: CFrame, camera: any, l: number, options: CameraOptions?): (CFrame, number)
	local o: CameraOptions = options or {}
	local reduced = o.Reduced == true
	local push = math.max(num(camera, "PushTime", 1.6), 1e-3)
	local baseFov = num(camera, "Fov", 50)
	local endFov = o.Fov or baseFov
	local k = if reduced then 1 else inOutCubic(l / push)
	local s = math.clamp(o.StartScale or 1, 0, 1) * (1 - k)
	local orbit = num(camera, "StartOrbit", 0) * s
	if not reduced then
		orbit += num(camera, "DriftDegrees", 0) * math.sin(math.max(0, l - push) * num(camera, "DriftRate", 0))
	end
	local cframe = Top3Stage.frame(spot)
		* CFrame.Angles(0, math.rad(orbit), 0)
		* CFrame.new(
			num(camera, "Side", 0),
			num(camera, "Height", 7.2) + num(camera, "StartUp", 0) * s,
			num(camera, "Back", 16.88) + num(camera, "StartBack", 0) * s
		)
		* CFrame.Angles(-math.rad(num(camera, "Pitch", 9) + num(camera, "StartPitch", 0) * s), 0, 0)
	local fov = endFov + (num(camera, "StartFov", baseFov) - baseFov) * s
	local kickAt = o.KickAt
	if kickAt ~= nil and not reduced then
		local since = l - kickAt
		local time = num(camera, "KickTime", 0)
		if since > 0 and since < time then
			local amount = (1 - since / time) * num(camera, "Kick", 0)
			cframe += cframe.RightVector * (math.sin(since * 90) * amount) + cframe.UpVector * (math.cos(since * 70) * amount)
		end
	end
	return cframe, fov
end

function Top3Stage.endCamera(spot: CFrame, camera: any): CFrame
	local cframe = Top3Stage.cameraAt(spot, camera, 0, { Reduced = true })
	return cframe
end

function Top3Stage.formation(formations: any, count: number, secondSide: string?, side: number?): { Vector2 }
	local list = if type(formations) == "table" then formations[count] or formations[3] else nil
	local points: { Vector2 } = {}
	if type(list) == "table" then
		for rank = 1, count do
			local point = list[rank]
			if typeof(point) ~= "Vector2" then
				break
			end
			points[rank] = point
		end
	end
	if secondSide == "Left" then
		if #points >= 3 then
			points[2], points[3] = points[3], points[2]
		elseif #points == 2 then
			local axis = side or 0
			for rank, point in points do
				points[rank] = Vector2.new(2 * axis - point.X, point.Y)
			end
		end
	end
	return points
end

function Top3Stage.designCards(points: { Vector2 }, camera: any, viewport: Vector2, fov: number?): { Vector2 }
	local spot = CFrame.lookAt(Vector3.zero, Vector3.zAxis)
	local eye = Top3Stage.endCamera(spot, camera)
	local view = fov or num(camera, "Fov", 50)
	local cards: { Vector2 } = {}
	for rank, point in points do
		cards[rank] = Lineup.project(eye, view, viewport, Top3Stage.toWorld(spot, point.X, 0, point.Y))
	end
	return cards
end

function Top3Stage.times(top3: any, rank: number, clipDelay: number): Times
	local lands = if type(top3) == "table" and type(top3.Land) == "table" then top3.Land else {}
	local land = lands[rank]
	if type(land) ~= "number" then
		land = if type(lands[#lands]) == "number" then lands[#lands] else 0
	end
	local at = land :: number
	return {
		Marker = at - num(top3, "MarkerLead", 0.55),
		Fall = at - num(top3, "FallTime", 0.42),
		Land = at,
		Plate = at + num(top3, "PlateDelay", 0.05),
		Clip = at + clipDelay,
	}
end

function Top3Stage.fall(l: number, times: Times, height: number, reduced: boolean?): (Phase, number)
	if l >= times.Land then
		return "Landed", 0
	end
	if reduced or l < times.Fall then
		return "Hidden", 0
	end
	local u = (l - times.Fall) / math.max(times.Land - times.Fall, 1e-3)
	return "Falling", height * (1 - u * u)
end

function Top3Stage.clipAt(
	clips: { string },
	start: number,
	l: number,
	lengths: { [string]: number },
	overlap: number
): (string, number, number?)
	if l < start or #clips == 0 then
		return "None", 0, nil
	end
	local at = start
	for index, name in clips do
		local length = lengths[name] or 0
		local after = clips[index + 1]
		local span = length
		if after ~= nil and length < math.huge and name ~= "Inspect" and after ~= "Inspect" and (lengths[after] or 0) > 0 then
			span = math.max(length - overlap, 0)
		end
		if l < at + span then
			return name, l - at, nil
		end
		at += span
	end
	return "None", 0, at
end

function Top3Stage.sway(l: number, rank: number, holdFrom: number, degrees: number, hz: number, easeIn: number): number
	local w = math.clamp((l - holdFrom) / math.max(easeIn, 1e-3), 0, 1)
	w = w * w * (3 - 2 * w)
	return math.rad(degrees) * w * math.sin(TAU * hz * l + rank * 1.7)
end

function Top3Stage.landingInk(effects: Effects, spec: InkSpec): Ink
	local tune = spec.Tuning
	local times = spec.Times
	local floor = spec.Floor + UP * 0.06
	local color = spec.Color
	local scale = spec.Scale
	local low = spec.Low == true
	local trailKey = spec.Key .. ":Trail"
	local markerKey = spec.Key .. ":Marker"
	local lastL: number? = nil
	local nextRipple = times.Marker
	local carrying = false
	local lastHeight: number? = nil
	local fallenDrops, fallenGoo = 0, 0

	local function safe(fn: any, ...: any)
		if type(fn) == "function" then
			pcall(fn, ...)
		end
	end

	local function land()
		safe(effects.Splat, floor, UP, color, (if low then tune.LowLandSize else tune.LandSize) * scale)
		if not low then
			safe(effects.Ring, floor, tune.MarkerRadius * scale, color)
			safe(effects.Spray, floor + UP * 0.1, UP, color, "JumpRipple", tune.RippleScale * scale, tune.Range)
		end
	end

	local function stop()
		if carrying then
			carrying = false
			safe(effects.Drop, trailKey)
		end
	end

	local function step(l: number, reduced: boolean?)
		local first = lastL == nil
		local from = lastL or l
		lastL = l
		if not first and from < times.Land and l >= times.Land then
			land()
		end
		-- the marker: an ink column with rising teardrops and swirl ripples where the player will land
		if l >= times.Marker and l < times.Land then
			safe(effects.Field, markerKey, floor, tune.MarkerRadius * scale, color, tune.Field)
			if l >= nextRipple then
				nextRipple = l + tune.PulseEvery
				if not low then
					safe(effects.Spray, floor + UP * 0.2, UP, color, "JumpRipple", tune.PulseScale * scale, tune.Range)
				end
			end
		end
		-- the flight: the trail follows the falling player, teardrops and goo drip off it
		if not reduced and l >= times.Fall and l < times.Land then
			local u = (l - times.Fall) / math.max(times.Land - times.Fall, 1e-3)
			local height = spec.Height * (1 - u * u)
			local at = floor + UP * (height + tune.Lift)
			safe(effects.Carry, trailKey, at, color, tune.Trail)
			carrying = true
			local previous = lastHeight
			if previous ~= nil then
				local fallen = math.max(0, previous - height)
				fallenDrops += fallen
				fallenGoo += fallen
				if fallenDrops >= tune.DropsEvery then
					fallenDrops = 0
					safe(effects.Spray, at, UP, color, "JumpTrail", 1, tune.Range)
				end
				if fallenGoo >= tune.GooEvery then
					fallenGoo = 0
					if not low then
						local speed = if l > from then fallen / (l - from) else 0
						safe(effects.Drip, at, -UP * speed, color, tune.GooWidth, "JumpGoo")
					end
				end
			end
			lastHeight = height
		else
			lastHeight = nil
			stop()
		end
	end

	return { Step = step, Stop = stop }
end

function Top3Stage.fromRenderer(renderer: any): Effects
	return {
		Carry = function(key: string, position: Vector3, color: Color3, preset: string)
			renderer:CarryInk(key, position, color, preset)
		end,
		Drop = function(key: string)
			renderer:DropInk(key)
		end,
		Drip = function(position: Vector3, velocity: Vector3, color: Color3, width: number?, style: string?)
			renderer:DripInk(position, velocity, color, width, style)
		end,
		Splat = function(position: Vector3, normal: Vector3, color: Color3, size: number, body: boolean?)
			renderer:PlayInkSplat(position, normal, color, size, body)
		end,
		Ring = function(center: Vector3, radius: number, color: Color3)
			renderer:PlayInkRing(center, radius, color)
		end,
		Spray = function(position: Vector3, direction: Vector3, color: Color3, set: string, scale: number?, range: number?)
			renderer:PlayInkSet(position, direction, color, set, scale, range)
		end,
		Field = function(key: string, position: Vector3, radius: number, color: Color3, preset: string)
			renderer:FieldInk(key, position, radius, color, preset)
		end,
	}
end

return table.freeze(Top3Stage)
