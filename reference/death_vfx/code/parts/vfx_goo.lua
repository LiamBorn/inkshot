------------------------------------------------------------------------------------------------
-- (death goo, 2026-10-09) goo bursts: strings of ink-mesh globs, each led by a head with the ink trail
------------------------------------------------------------------------------------------------

local GOLDEN_ANGLE = math.pi * (3 - math.sqrt(5))

-- The `index`-th (1-based) of `count` directions spread evenly (a golden-angle spiral, equal areas) over the cap of
-- `cone` degrees around `axis` (nil: the whole sphere), turned by `phase` radians.
function ShotVfx.gooDirection(axis: Vector3?, cone: number, index: number, count: number, phase: number): Vector3
	local up = if axis ~= nil and axis.Magnitude > 1e-6 then axis.Unit else Vector3.yAxis
	local cosMax = if axis ~= nil then math.cos(math.rad(math.clamp(cone, 0, 180))) else -1
	local cosTheta = 1 - (index - 0.5) / math.max(count, 1) * (1 - cosMax)
	local sinTheta = math.sqrt(math.max(0, 1 - cosTheta * cosTheta))
	local phi = index * GOLDEN_ANGLE + phase
	local reference = if math.abs(up.Y) < 0.95 then Vector3.yAxis else Vector3.xAxis
	local right = up:Cross(reference).Unit
	local forward = right:Cross(up).Unit
	return (up * cosTheta + right * (sinTheta * math.cos(phi)) + forward * (sinTheta * math.sin(phi))).Unit
end

-- `direction` turned out of the cone of `degrees` around `toward` (the way to the victim's camera), keeping its
-- bearing around it; directions already outside come back unchanged.
function ShotVfx.awayFrom(direction: Vector3, toward: Vector3, degrees: number): Vector3
	local c = toward.Unit
	local cosLimit = math.cos(math.rad(degrees))
	local along = direction:Dot(c)
	if along <= cosLimit then
		return direction
	end
	local side = direction - c * along
	if side.Magnitude < 1e-3 then
		side = c:Cross(if math.abs(c.Y) < 0.95 then Vector3.yAxis else Vector3.xAxis)
	end
	return (c * cosLimit + side.Unit * math.sin(math.rad(degrees))).Unit
end

local function cameraPosition(self: Self): Vector3?
	local camera = self._options.Camera
	if camera == nil then
		return nil
	end
	local ok, at = pcall(camera)
	return if ok and typeof(at) == "Vector3" then at else nil
end

-- The oldest live goo bit makes room (goo has its own budget: the tier's Goo.MaxLive); among bits as old (bursts of the
-- same frame) the smallest, a bead near a body, before a string's head.
local function makeGooRoom(self: Self): boolean
	local oldest: number? = nil
	for index, bit in self._bits do
		if bit.Goo then
			local current = if oldest ~= nil then self._bits[oldest :: number] else nil
			if current == nil or bit.Age > current.Age or (bit.Age == current.Age and bit.Size.X < current.Size.X) then
				oldest = index
			end
		end
	end
	if oldest ~= nil then
		dropBit(self, oldest)
		return true
	end
	return false
end

local function spawnGoo(
	self: Self,
	origin: Vector3,
	velocity: Vector3,
	color: Color3,
	size: number,
	life: number,
	look: any,
	floorY: number?,
	plane: Vector3?,
	hideNear: number?
): Bit
	-- (a lower tier's budget is met at once, not as the old bits expire)
	while self._goo >= self._tier.Goo.MaxLive do
		if not makeGooRoom(self) then
			break
		end
	end
	local bit = takeBit(self, color, true)
	bit.Goo = true
	bit.Size = Vector3.new(size, size, size)
	bit.Position = origin
	bit.Velocity = velocity
	bit.Life = life
	bit.Gravity = look.Gravity
	bit.Drag = look.Drag
	bit.Shrink = look.Shrink
	bit.Stretch = look.Stretch
	bit.Speed0 = math.max(velocity.Magnitude, 1)
	bit.FloorY = floorY
	bit.PlaneOrigin = if plane ~= nil then origin else nil
	bit.PlaneNormal = plane
	bit.HideNear = hideNear
	table.insert(self._bits, bit)
	self._goo += 1
	self._stats.GooSpawned += 1
	return bit
end

-- A burst of goo strings (a ShotVfxConfig.GooBursts preset) out of `position`, spread around `axis` (the floor's or
-- wall's normal; nil = every way: a death in the air): each a head glob carrying the ink trail and shedding goo
-- drips, its beads strung out behind it; they slow, hang, droop and shrink away, ending on the floor (or back in the
-- wall) they reach. A share of the strings (AltShare) in `altColor`. `scale` sizes the whole burst. `cameraSafe`
-- (the victim's own view): no string toward the camera and nothing right at the lens. Thinner far away or with
-- MaxBursts already showing; none past Lod.Thin. Returns the strings drawn.
function Methods.GooBurst(
	self: Self,
	position: Vector3,
	axis: Vector3?,
	color: Color3,
	altColor: Color3?,
	preset: string,
	scale: number?,
	cameraSafe: boolean?
): number
	local look = (CFG.GooBursts :: any)[preset]
	if self._destroyed or look == nil or not finite(position) then
		return 0
	end
	local distance = cameraDistance(self, position)
	if distance > look.Lod.Thin then
		return 0
	end
	local clock = self._clock
	local index = 1
	while index <= #self._gooBursts do
		if self._gooBursts[index] <= clock then
			table.remove(self._gooBursts, index)
		else
			index += 1
		end
	end
	local tier = self._tier.Goo
	local thin = distance > look.Lod.Full or #self._gooBursts >= tier.MaxBursts
	local strands = math.max(1, math.floor(look.Strands * tier.StrandScale * (if thin then look.Lod.ThinShare else 1) + 0.5))
	local beads = math.max(0, math.floor(look.Beads * tier.BeadScale + 0.5))
	local size = if type(scale) == "number" and scale > 0 then scale else 1
	local up = if axis ~= nil and finite(axis) and axis.Magnitude > 1e-3 then axis.Unit else nil
	local wall = up ~= nil and math.abs(up.Y) < 0.7
	-- on a wall the strings stay in front of it, their beads' jitter included
	local cone = if wall then math.min(look.Cone, 90 - look.Jitter - 5) else look.Cone
	-- where the strings end: on the floor below (a wall burst's droop too), and back in the wall they burst out of
	local floorY: number? = nil
	local plane: Vector3? = if wall then up else nil
	local ground = self._options.Ground
	if ground ~= nil then
		local ok, hit = pcall(ground, position + Vector3.new(0, 0.5, 0), Vector3.new(0, -look.FloorProbe, 0))
		if ok and typeof(hit) == "Vector3" then
			floorY = hit.Y
		end
	end
	local toCamera: Vector3? = nil
	local hideNear: number? = nil
	if cameraSafe == true then
		hideNear = look.CameraSafe.Near
		local camera = cameraPosition(self)
		if camera ~= nil and (camera - position).Magnitude > 1e-3 then
			toCamera = (camera - position).Unit
		end
	end
	local rng = self._rng
	local phase = rng:NextNumber() * math.pi * 2
	local altEvery = if altColor ~= nil and look.AltShare > 0 then math.max(2, math.floor(1 / look.AltShare + 0.5)) else 0
	local trails = tier.Trails and not thin and look.Trail ~= nil
	local drips = tier.Drips and not thin and look.Drip ~= nil
	self._gooSerial += 1
	local burst = self._gooSerial
	local longest = 0
	for strand = 1, strands do
		local direction = ShotVfx.gooDirection(up, cone, strand, strands, phase)
		if toCamera ~= nil then
			direction = ShotVfx.awayFrom(direction, toCamera :: Vector3, look.CameraSafe.Angle)
		end
		local ink = if altEvery > 0 and strand % altEvery == 0 then altColor :: Color3 else color
		local speed = pick(rng, look.Speed) * size
		local origin = position + direction * look.Start * size
		local headLife = pick(rng, look.HeadLife)
		local head = spawnGoo(self, origin, direction * speed, ink, pick(rng, look.HeadSize) * size, headLife, look, floorY, plane, hideNear)
		longest = math.max(longest, headLife)
		for bead = 1, beads do
			-- the first bead rides right behind the head, the last near the body: big to small
			local t = if beads > 1 then (bead - 1) / (beads - 1) else 0
			local share = look.BeadSpeed[2] + (look.BeadSpeed[1] - look.BeadSpeed[2]) * t
			local way = ShotVfx.coneDirection(direction, look.Jitter, rng:NextNumber(), rng:NextNumber())
			local beadSize = (look.BeadSize[1] + (look.BeadSize[2] - look.BeadSize[1]) * t) * size
			local beadLife = pick(rng, look.BeadLife)
			spawnGoo(self, origin, way * speed * share, ink, beadSize, beadLife, look, floorY, plane, hideNear)
			longest = math.max(longest, beadLife)
		end
		if trails or drips then
			table.insert(self._gooHeads, {
				Bit = head,
				Serial = head.Serial,
				Key = if trails then ("goo:%d:%d"):format(burst, strand) else nil,
				Trail = look.Trail,
				Color = ink,
				DripStyle = if drips then look.Drip else nil,
				DripEvery = look.DripEvery,
				DripIn = look.DripEvery * rng:NextNumber(),
				DripWidth = look.DripWidth * size,
			})
		end
	end
	if not thin then
		table.insert(self._gooBursts, clock + longest) -- MaxBursts counts the full bursts showing
	end
	self._stats.GooBursts += 1
	if thin then
		self._stats.GooThinned += 1
	end
	return strands
end

-- Each frame after the bits moved: goo heads carry their ink trail and shed drips; a head that is gone (shrunk away,
-- landed, recycled) or hidden at the lens drops its trail.
local function stepGooHeads(self: Self, step: number, camera: Vector3?)
	local index = 1
	while index <= #self._gooHeads do
		local head = self._gooHeads[index]
		local bit = head.Bit
		local alive = bit.Serial == head.Serial
		local hidden = alive
			and bit.HideNear ~= nil
			and camera ~= nil
			and (bit.Position - (camera :: Vector3)).Magnitude < (bit.HideNear :: number)
		if head.Key ~= nil and (not alive or hidden) then
			Methods.Drop(self, head.Key :: string)
			head.Key = nil
		end
		if not alive then
			local last = #self._gooHeads
			self._gooHeads[index] = self._gooHeads[last]
			self._gooHeads[last] = nil
		else
			if head.Key ~= nil then
				Methods.Carry(self, head.Key :: string, bit.Position, head.Color, head.Trail)
			end
			if head.DripStyle ~= nil and not hidden then
				head.DripIn -= step
				if head.DripIn <= 0 then
					head.DripIn += head.DripEvery
					Methods.Drip(self, bit.Position, bit.Velocity, head.Color, head.DripWidth, head.DripStyle)
				end
			end
			index += 1
		end
	end
end

