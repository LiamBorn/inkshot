-- (squid VFX, 2026-10-08) Where a squid's ink splash sits: the floor within SQUID_FLOOR_REACH under `position`, else
-- (a wall swimmer, when `walls`) the nearest wall within SQUID_WALL_REACH around it. Returns the point and the
-- surface's normal, or nil when neither is near.
local function squidSurface(position: Vector3, velocity: Vector3?, walls: boolean): (Vector3?, Vector3?)
	local map = Workspace:FindFirstChild(Keys.Instances.ActiveMap)
	if map == nil or not isFiniteVector(position) then
		return nil, nil
	end
	groundParams.FilterDescendantsInstances = { map }
	local floor = Workspace:Raycast(position + Vector3.new(0, 0.5, 0), Vector3.new(0, -(SQUID_FLOOR_REACH + 0.5), 0), groundParams)
	if floor ~= nil then
		return floor.Position, floor.Normal
	end
	if not walls then
		return nil, nil
	end
	local probes = table.clone(WALL_PROBES)
	local flat = if velocity ~= nil and isFiniteVector(velocity) then Vector3.new(velocity.X, 0, velocity.Z) else Vector3.zero
	if flat.Magnitude > 1e-3 then
		table.insert(probes, flat.Unit)
	end
	local best: RaycastResult? = nil
	for _, direction in probes do
		local hit = Workspace:Raycast(position, direction * SQUID_WALL_REACH, groundParams)
		if hit ~= nil and math.abs(hit.Normal.Y) < 0.7 and (best == nil or hit.Distance < (best :: RaycastResult).Distance) then
			best = hit
		end
	end
	if best ~= nil then
		return (best :: RaycastResult).Position, (best :: RaycastResult).Normal
	end
	return nil, nil
end

-- (squid VFX) A squid splash recipe (FormSplash / DiveSplash: the reference video's burst of ink globs, swirl rings and
-- bubbles) on the ink under or beside `position`, a wall's too: the recipe's Ground lines take the surface found
-- instead of the floor below. One local splash per moment (back to kid form in ink also emerges; a ledge pop also
-- emerges): the first one plays. Other players' splashes throw fewer globs the further they are (SQUID_NEAR).
local function playSquidSplash(name: string, position: Vector3, velocity: Vector3?, options: PlayOptions): boolean
	if options.Local then
		local now = os.clock()
		if now - lastLocalSplashAt < LOCAL_SPLASH_GAP then
			return false
		end
		lastLocalSplashAt = now
	else
		local beyond = (distanceToCamera(position) - SQUID_NEAR) / math.max(1, params.EffectDistance - SQUID_NEAR)
		options.Count = math.clamp(1 - beyond * (1 - SQUID_FAR_GLOBS), SQUID_FAR_GLOBS, 1)
	end
	local point, normal = squidSurface(position, velocity, true)
	options.Normal = normal
	options.Surface = true
	return playRecipe(name, point or position, options)
end

-- (squid VFX) A swimmer's wake: rings and globs on floor ink (SwimWake); on a wall, no floor under it, the teardrops
-- kicked back (WallWake).
local function playWake(position: Vector3, velocity: Vector3, color: Color3, isLocal: boolean)
	local direction = if velocity.Magnitude > 1e-3 then velocity.Unit else Vector3.zAxis
	local point, normal = squidSurface(position, nil, false)
	if point ~= nil then
		playRecipe("SwimWake", point, { Color = color, Direction = direction, Normal = normal, Surface = true, Local = isLocal })
	else
		playRecipe("WallWake", position, { Color = color, Direction = direction, Local = isLocal })
	end
end

