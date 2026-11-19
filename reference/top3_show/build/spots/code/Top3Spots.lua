--!strict
--[[
	Top3Spots — the Top 3 show's announce spots in a map (Top 3 build, 2026-10-21; reference/top3_show/PLAN.md §9 M1-M5,
	build/CONTRACT.md "Spots"). At the end of a match the server picks one of the round map's spots (MatchMachine
	_buildShowcase -> Showcase.Spot) and every client's MatchEndShow drops the top 3 onto it.

	Authoring: <map>.Showcase.Top3 holds one BasePart per spot, named (AlphaStage, Tower, ...): Anchored, CanCollide /
	CanQuery / CanTouch false, Transparency 1. Its Position is the 1st's feet ON the floor, its front (LookVector,
	flattened) the way the three face, toward the camera. Attributes: Weight (number, default 1; 0 or less leaves the
	spot out), Enabled (boolean, default true), Fov (number 1..120, optional: the end camera's field of view).

	Spot space (CONTRACT.md): F = the spot's flattened LookVector, right = Vector3.yAxis:Cross(F) (screen right as the end
	camera sees it); a spot-space point (x, y, z) -> Position + right * x + Vector3.yAxis * y + F * z. The end camera
	stands at (Side, Height, Back) and looks along -F, Pitch degrees down, FOV Fov (vertical) (MatchEndConfig.Top3.Camera).
	The stand points are MatchEndConfig.Top3.Formation[count] (X = screen right, Y = spot-space z); SecondSide "Left"
	mirrors their X.

	  Top3Spots.FOLDER, Top3Spots.SUB          "Showcase", "Top3"
	  Top3Spots.list(map?) -> { Spot }          the enabled spots, sorted by Name. Spot = { Name, CFrame, Weight, Fov? }
	                                            (CFrame: upright, at the part's position, facing F). Names are ids: a
	                                            repeated one counts once (the lowest position; check flags it)
	  Top3Spots.find(map?, name) -> Spot?       one enabled spot by name
	  Top3Spots.axes(cframe) -> (F, right)
	  Top3Spots.toWorld(cframe, x, y, z) -> Vector3
	  Top3Spots.camera(cframe, cameraCfg?) -> CFrame                the end pose (default MatchEndConfig.Top3.Camera)
	  Top3Spots.stand(cframe, count, secondSide?) -> { Vector3 }    the stand points, before the floor snap
	  Top3Spots.check(map, spot, count?, params?) -> Check
	      spot: a Spot, a spot BasePart, a spot's name or a CFrame; count: default Top3.Count. Fails (Issues) on: a stand
	      point with no floor within ±Limits.Floor studs of the spot's height (a ray from Limits.Above above to
	      Limits.Below below, like the show's feet snap); anything between the end camera and a player's head or chest
	      (the map's geometry and its visible non-query parts: decor, base forcefields); the end camera inside geometry
	      (from each chest to the camera and Limits.CameraRoom past it); a stand point outside MapBounds (the box) or the
	      camera outside its footprint; something solid over a stand point (or within Limits.BodyRadius of it) up to
	      FallHeight (the drop-in would fall through it); a spot part that collides, is queried or touched, or shares its
	      name with another. Notes (not failures): the push-in's start pose (StartBack / StartUp / StartOrbit, as the
	      mock-up's spotCamera) looking through something, or outside MapBounds.
	      params: a RaycastParams (default Include = { map }) or { World: WorldRoot?, Raycast: RaycastParams?,
	      SecondSide: string?, Camera: table? }. The rays run in params.World, else in the WorldRoot holding the map
	      (Workspace, or a WorldModel parented in the DataModel: a spec checks a ServerStorage map through a copy there).
	      Check = { Ok, Issues: { string }, Notes: { string }, Camera: CFrame?, Stand: { Vector3 }, Feet: { Vector3? } }

	Pure: no side effects, nothing yields; requiring it reads MatchEndConfig only.
	Owner: Top 3 build (t3-spots), 2026-10-21; records in reference/top3_show/build/spots/CHANGES.md.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MatchEndConfig = require(ReplicatedStorage.Shared.Config.MatchEndConfig)
local MapConventions = require(script.Parent.MapConventions)
local MapQuery = require(script.Parent.MapQuery)

export type Spot = {
	Name: string,
	CFrame: CFrame,
	Weight: number,
	Fov: number?,
}

export type Check = {
	Ok: boolean,
	Issues: { string },
	Notes: { string },
	Camera: CFrame?,
	Stand: { Vector3 },
	Feet: { Vector3? },
}

local UP = Vector3.yAxis
local TOP3: any = (MatchEndConfig :: any).Top3
local RANKS = { "1st", "2nd", "3rd" }

-- used when MatchEndConfig.Top3 lacks a key (the values it shipped with, 2026-10-21)
local DEFAULT_CAMERA: { [string]: number } = {
	Fov = 50,
	Height = 7.2,
	Pitch = 9,
	Back = 16.88,
	Side = -0.21,
	StartBack = 14,
	StartUp = 5,
	StartOrbit = -12,
	StartFov = 56,
	StartPitch = 6,
}
local DEFAULT_FORMATION: { [number]: { Vector2 } } = {
	[3] = { Vector2.new(0, 0), Vector2.new(10.15, -6.24), Vector2.new(-10.0, -6.24) },
	[2] = { Vector2.new(-3.74, 0), Vector2.new(4.55, -6.24) },
	[1] = { Vector2.new(-0.21, 0) },
}

local Top3Spots = {}

Top3Spots.FOLDER = (MapConventions.Folders :: any).Showcase or "Showcase"
Top3Spots.SUB = "Top3"

-- check's numbers (studs unless noted)
Top3Spots.Limits = table.freeze({
	Floor = 1.5, -- a stand point's floor must be within this of the spot's height
	Above = 3, -- the floor ray starts this far above a stand point ...
	Below = 6, -- ... and reaches this far below it
	FloorNormalY = 0.7, -- a floor faces up at least this much (the line-up's standing rule)
	Head = 5, -- above the feet: the head the camera must see (MatchEndShow's standing())
	Chest = 2.6, -- MatchEndShow.ChestHeight
	SightMargin = -0.25, -- a sight line stops this short of the head or chest (a player may stand against a wall)
	CameraRoom = 0.75, -- past the camera that must be free too (MatchEndShow's freeFraction margin)
	FallClear = 0.5, -- the drop-in check starts this far above the feet ...
	BodyRadius = 1.2, -- ... at the stand point and this far round it (a kid's shoulders)
	ScreenTransparency = 0.9, -- a non-query part below this transparency (decor, forcefields) blocks the view too
})

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

local function camNumber(cfg: any?, key: string): number
	local value = if type(cfg) == "table" then cfg[key] else nil
	if type(value) ~= "number" then
		local section = if type(TOP3) == "table" then TOP3.Camera else nil
		value = if type(section) == "table" then section[key] else nil
	end
	if type(value) ~= "number" then
		value = DEFAULT_CAMERA[key]
	end
	return value :: number
end

--[[
	The way a spot's three face (its flattened LookVector; +Z when it points straight up or down) and screen right as the
	end camera sees it (Vector3.yAxis:Cross(F)).
]]
function Top3Spots.axes(cframe: CFrame): (Vector3, Vector3)
	local look = flat(cframe.LookVector)
	local forward = if look.Magnitude > 1e-4 then look.Unit else Vector3.zAxis
	return forward, UP:Cross(forward)
end

--[[
	A spot-space point (x = screen right, y = up, z = toward the camera; studs) in the world.
]]
function Top3Spots.toWorld(cframe: CFrame, x: number, y: number, z: number): Vector3
	local forward, right = Top3Spots.axes(cframe)
	return cframe.Position + right * x + UP * y + forward * z
end

-- A camera at spot-space (x, height, z) looking along -F turned `turn` degrees round +Y and `pitch` degrees down.
local function pose(cframe: CFrame, x: number, height: number, z: number, turn: number, pitch: number): CFrame
	local forward = Top3Spots.axes(cframe)
	local position = Top3Spots.toWorld(cframe, x, height, z)
	local look = CFrame.Angles(0, math.rad(turn), 0):VectorToWorldSpace(-forward)
	local down = math.rad(pitch)
	return CFrame.lookAt(position, position + look * math.cos(down) - UP * math.sin(down))
end

--[[
	The end camera's pose for a spot: at spot-space (Side, Height, Back), looking along -F, Pitch degrees down.
	`cameraCfg`: a table with any of those keys (default MatchEndConfig.Top3.Camera). The FOV is the caller's
	(Fov, or the spot's Fov attribute).
]]
function Top3Spots.camera(cframe: CFrame, cameraCfg: any?): CFrame
	return pose(
		cframe,
		camNumber(cameraCfg, "Side"),
		camNumber(cameraCfg, "Height"),
		camNumber(cameraCfg, "Back"),
		0,
		camNumber(cameraCfg, "Pitch")
	)
end

-- The push-in's first pose (the mock-up's spotCamera with back / up / orbit / pitchAdd): Back + StartBack and Side
-- turned StartOrbit degrees round the 1st's feet, Height + StartUp, Pitch + StartPitch.
local function startCamera(cframe: CFrame, cameraCfg: any?): CFrame
	local orbit = camNumber(cameraCfg, "StartOrbit")
	local o = math.rad(orbit)
	local x = camNumber(cameraCfg, "Side")
	local z = camNumber(cameraCfg, "Back") + camNumber(cameraCfg, "StartBack")
	return pose(
		cframe,
		x * math.cos(o) + z * math.sin(o),
		camNumber(cameraCfg, "Height") + camNumber(cameraCfg, "StartUp"),
		-x * math.sin(o) + z * math.cos(o),
		orbit,
		camNumber(cameraCfg, "Pitch") + camNumber(cameraCfg, "StartPitch")
	)
end

local function formation(count: number): { Vector2 }
	local configured = if type(TOP3) == "table" then TOP3.Formation else nil
	local n = math.floor(count)
	while n > 0 do
		local list = if type(configured) == "table" then configured[n] else nil
		if type(list) == "table" and #list > 0 then
			return list
		end
		if DEFAULT_FORMATION[n] then
			return DEFAULT_FORMATION[n]
		end
		n -= 1
	end
	return {}
end

--[[
	The stand points of `count` players (1..3; more stand as 3) in a spot, on the spot's floor plane (before the floor
	snap): MatchEndConfig.Top3.Formation[count], X mirrored when `secondSide` (default Top3.SecondSide) is "Left".
]]
function Top3Spots.stand(cframe: CFrame, count: number, secondSide: string?): { Vector3 }
	local side = secondSide or (if type(TOP3) == "table" then TOP3.SecondSide else nil)
	local mirror = if side == "Left" then -1 else 1
	local points: { Vector3 } = {}
	for _, offset in formation(count) do
		table.insert(points, Top3Spots.toWorld(cframe, offset.X * mirror, 0, offset.Y))
	end
	return points
end

local function spotsFolder(map: Instance?): Instance?
	if typeof(map) ~= "Instance" then
		return nil
	end
	local showcase = map:FindFirstChild(Top3Spots.FOLDER)
	return if showcase ~= nil then showcase:FindFirstChild(Top3Spots.SUB) else nil
end

-- The upright spot frame of a part: its position, facing its flattened LookVector.
local function frameOf(cframe: CFrame): CFrame
	local forward = Top3Spots.axes(cframe)
	return CFrame.lookAt(cframe.Position, cframe.Position + forward)
end

-- A spot part as a Spot, or nil when it is not a BasePart, is disabled or weighs 0 or less.
local function spotOf(item: Instance): Spot?
	if not item:IsA("BasePart") or item:GetAttribute("Enabled") == false then
		return nil
	end
	local weight = 1
	local given = item:GetAttribute("Weight")
	if type(given) == "number" then
		if given <= 0 then
			return nil
		elseif given == given and given < math.huge then
			weight = given
		end
	end
	local fov = item:GetAttribute("Fov")
	return {
		Name = item.Name,
		CFrame = frameOf(item.CFrame),
		Weight = weight,
		Fov = if type(fov) == "number" and fov >= 1 and fov <= 120 then fov else nil,
	}
end

-- Name order; a repeated name (an authoring mistake check flags) ordered by position, so every machine keeps the same one.
local function before(a: Spot, b: Spot): boolean
	if a.Name ~= b.Name then
		return a.Name < b.Name
	end
	local p, q = a.CFrame.Position, b.CFrame.Position
	if p.X ~= q.X then
		return p.X < q.X
	elseif p.Y ~= q.Y then
		return p.Y < q.Y
	end
	return p.Z < q.Z
end

--[[
	The map's enabled spots (Showcase.Top3 BaseParts), sorted by name. A map without the folder has none. A name is a
	spot's id (the server sends it): a repeated one counts once, the lowest position (X, then Y, then Z) kept.
]]
function Top3Spots.list(map: Instance?): { Spot }
	local spots: { Spot } = {}
	local folder = spotsFolder(map)
	if folder == nil then
		return spots
	end
	for _, item in folder:GetChildren() do
		local spot = spotOf(item)
		if spot ~= nil then
			table.insert(spots, spot)
		end
	end
	table.sort(spots, before)
	local unique: { Spot } = {}
	for _, spot in spots do
		local last = unique[#unique]
		if last == nil or last.Name ~= spot.Name then
			table.insert(unique, spot)
		end
	end
	return unique
end

--[[
	One enabled spot by name (nil: no such spot, or it is disabled -> the show's fallback).
]]
function Top3Spots.find(map: Instance?, name: string?): Spot?
	if type(name) ~= "string" then
		return nil
	end
	for _, spot in Top3Spots.list(map) do
		if spot.Name == name then
			return spot
		end
	end
	return nil
end

------------------------------------------------------------------------------------------------
-- check
------------------------------------------------------------------------------------------------

-- Where along from -> to (0..1) the segment enters an oriented box; 1 = never (MatchEndShow.segmentEntry).
local function segmentEntry(cframe: CFrame, size: Vector3, from: Vector3, to: Vector3): number
	local a = cframe:PointToObjectSpace(from)
	local d = cframe:PointToObjectSpace(to) - a
	local half = size / 2
	local low, high = 0, 1
	for axis = 1, 3 do
		local o = if axis == 1 then a.X elseif axis == 2 then a.Y else a.Z
		local v = if axis == 1 then d.X elseif axis == 2 then d.Y else d.Z
		local h = if axis == 1 then half.X elseif axis == 2 then half.Y else half.Z
		if math.abs(v) < 1e-9 then
			if o < -h or o > h then
				return 1
			end
		else
			local t1, t2 = (-h - o) / v, (h - o) / v
			if t1 > t2 then
				t1, t2 = t2, t1
			end
			low, high = math.max(low, t1), math.min(high, t2)
			if low > high then
				return 1
			end
		end
	end
	return low
end

type Probe = {
	World: WorldRoot,
	Params: RaycastParams,
	Screens: { BasePart },
	Map: Instance,
}

local function cast(probe: Probe, origin: Vector3, direction: Vector3): RaycastResult?
	local ok, result = pcall(function(): RaycastResult?
		return probe.World:Raycast(origin, direction, probe.Params)
	end)
	return if ok then result else nil
end

-- The map's visible parts rays cannot see (CanQuery false; decor, forcefields), as MatchEndShow's screensOf.
local function screensOf(map: Instance, showcase: Instance?): { BasePart }
	local parts: { BasePart } = {}
	for _, item in map:GetDescendants() do
		if
			item:IsA("BasePart")
			and not item.CanQuery
			and item.Transparency < Top3Spots.Limits.ScreenTransparency
			and not item:HasTag(Keys.Tags.KillVolume)
			and not item:HasTag(Keys.Tags.MapBounds)
			and not (showcase ~= nil and item:IsDescendantOf(showcase))
		then
			table.insert(parts, item)
		end
	end
	return parts
end

-- The first thing between `from` and `to` (+ `margin` studs past it; negative: stops short), or nil when clear.
local function blocker(probe: Probe, from: Vector3, to: Vector3, margin: number): Instance?
	local offset = to - from
	local length = offset.Magnitude
	if length < 1e-3 then
		return nil
	end
	local reach = math.max(length + margin, 0.01)
	local hit = cast(probe, from, offset.Unit * reach)
	if hit ~= nil then
		return hit.Instance
	end
	local beyond = from + offset.Unit * reach
	for _, part in probe.Screens do
		if segmentEntry(part.CFrame, part.Size, from, beyond) < 1 then
			return part
		end
	end
	return nil
end

local function nameOf(map: Instance, item: Instance?): string
	if item == nil then
		return "?"
	end
	local full, root = item:GetFullName(), map:GetFullName()
	return if string.sub(full, 1, #root + 1) == root .. "." then string.sub(full, #root + 2) else full
end

local function fmt(v: Vector3): string
	return string.format("(%.1f, %.1f, %.1f)", v.X, v.Y, v.Z)
end

-- The spot to check: (upright frame, label, its part if any) from a Spot, a BasePart, a name (any part in the map's
-- folder, enabled or not) or a CFrame.
local function resolveSpot(map: Instance, spot: any): (CFrame?, string, BasePart?)
	if typeof(spot) == "CFrame" then
		return frameOf(spot), "CFrame", nil
	elseif typeof(spot) == "Instance" and spot:IsA("BasePart") then
		return frameOf(spot.CFrame), spot.Name, spot
	end
	local name = if type(spot) == "string" then spot elseif type(spot) == "table" then tostring(spot.Name) else tostring(spot)
	local folder = spotsFolder(map)
	local found = if folder ~= nil then folder:FindFirstChild(name) else nil
	local part: BasePart? = if found ~= nil and found:IsA("BasePart") then found else nil
	if type(spot) == "table" and typeof(spot.CFrame) == "CFrame" then
		return frameOf(spot.CFrame), name, part
	elseif part ~= nil then
		return frameOf(part.CFrame), name, part
	end
	return nil, name, nil
end

local function inside(bounds: MapQuery.Rect, point: Vector3, withHeight: boolean): boolean
	local inFootprint = point.X >= bounds.MinX and point.X <= bounds.MaxX and point.Z >= bounds.MinZ and point.Z <= bounds.MaxZ
	return inFootprint and (not withHeight or (point.Y >= bounds.MinY and point.Y <= bounds.MaxY))
end

--[[
	Checks one spot of a map for `count` players (default MatchEndConfig.Top3.Count). See the header.
]]
function Top3Spots.check(map: Instance?, spot: any, count: number?, params: any?): Check
	local issues: { string } = {}
	local notes: { string } = {}
	local result: Check = { Ok = false, Issues = issues, Notes = notes, Camera = nil, Stand = {}, Feet = {} }
	if typeof(map) ~= "Instance" then
		table.insert(issues, "no map")
		return result
	end
	local frame, label, part = resolveSpot(map, spot)
	if frame == nil then
		table.insert(issues, string.format("no spot %q in %s.%s.%s", label, map.Name, Top3Spots.FOLDER, Top3Spots.SUB))
		return result
	end
	if part ~= nil and (part.CanCollide or part.CanQuery or part.CanTouch or not part.Anchored or part.Transparency < 1) then
		table.insert(issues, string.format("the spot part %s must be Anchored, CanCollide / CanQuery / CanTouch false and Transparency 1", label))
	end
	local folder = spotsFolder(map)
	if folder ~= nil and typeof(spot) ~= "CFrame" then
		local same = 0
		for _, child in folder:GetChildren() do
			if child.Name == label and child:IsA("BasePart") then
				same += 1
			end
		end
		if same > 1 then
			table.insert(issues, string.format("%d spot parts are named %q: names must be unique (the server sends the name)", same, label))
		end
	end
	local options: any = if type(params) == "table" then params else {}
	local world: any = options.World or map:FindFirstAncestorWhichIsA("WorldRoot")
	if world == nil then
		table.insert(issues, map.Name .. " is not in a WorldRoot, so rays cannot see it (check a copy in a WorldModel, or pass params.World)")
		return result
	end
	local rayParams: RaycastParams
	if typeof(params) == "RaycastParams" then
		rayParams = params
	elseif typeof(options.Raycast) == "RaycastParams" then
		rayParams = options.Raycast
	else
		rayParams = RaycastParams.new()
		rayParams.FilterType = Enum.RaycastFilterType.Include
		rayParams.FilterDescendantsInstances = { map }
	end
	local probe: Probe = {
		World = world,
		Params = rayParams,
		Screens = screensOf(map, map:FindFirstChild(Top3Spots.FOLDER)),
		Map = map,
	}
	local limits = Top3Spots.Limits
	local players = count or (if type(TOP3) == "table" and type(TOP3.Count) == "number" then TOP3.Count else 3)
	local cameraCfg = options.Camera
	local stand = Top3Spots.stand(frame, players, options.SecondSide)
	local camera = Top3Spots.camera(frame, cameraCfg)
	result.Camera = camera
	result.Stand = stand
	local spotY = frame.Position.Y
	local eye = camera.Position

	-- the floor under each stand point, and nothing solid over it up to the drop-in's height (a body's width)
	local fallHeight = if type(TOP3) == "table" and type(TOP3.FallHeight) == "number" then TOP3.FallHeight else 34
	local forward, right = Top3Spots.axes(frame)
	local around = { Vector3.zero, right * limits.BodyRadius, -right * limits.BodyRadius, forward * limits.BodyRadius, -forward * limits.BodyRadius }
	local feet: { Vector3? } = {}
	for rank, point in stand do
		local who = RANKS[rank] or ("#" .. rank)
		local hit = cast(probe, point + UP * limits.Above, -UP * (limits.Above + limits.Below))
		local floor: Vector3? = nil
		if hit == nil then
			table.insert(issues, string.format("%s: no floor under %s (%.1f above to %.1f below)", who, fmt(point), limits.Above, limits.Below))
		elseif hit.Normal.Y < limits.FloorNormalY then
			table.insert(issues, string.format("%s: %s under %s is not a floor (normal y %.2f)", who, nameOf(map, hit.Instance), fmt(point), hit.Normal.Y))
		elseif math.abs(hit.Position.Y - spotY) > limits.Floor then
			table.insert(issues, string.format("%s: the floor under %s is %.2f studs off the spot's height (%s)", who, fmt(point), hit.Position.Y - spotY, nameOf(map, hit.Instance)))
		else
			floor = hit.Position
		end
		feet[rank] = floor
		local base = floor or point
		local over: RaycastResult? = nil
		for _, offset in around do
			local at = base + offset
			over = cast(probe, at + UP * fallHeight, -UP * (fallHeight - limits.FallClear))
				or cast(probe, at + UP * limits.FallClear, UP * (fallHeight - limits.FallClear))
			if over ~= nil then
				break
			end
		end
		if over ~= nil then
			table.insert(issues, string.format("%s: %s is over the stand point (%.1f studs up; the drop-in falls %g)", who, nameOf(map, over.Instance), over.Position.Y - base.Y, fallHeight))
		end
	end
	result.Feet = feet

	-- the end camera: room around it, a clear view of every head and chest, inside the map's footprint
	for rank, point in stand do
		local who = RANKS[rank] or ("#" .. rank)
		local base = feet[rank] or point
		local chest = base + UP * limits.Chest
		local room = blocker(probe, chest, eye, limits.CameraRoom)
		if room ~= nil then
			table.insert(issues, string.format("%s: the end camera %s has %s between it and the %s's chest (or is inside it)", who, fmt(eye), nameOf(map, room), who))
		else
			for _, height in { limits.Head, limits.Chest } do
				local target = base + UP * height
				local block = blocker(probe, eye, target, limits.SightMargin)
				if block ~= nil then
					table.insert(issues, string.format("%s: %s hides the %s from the end camera", who, nameOf(map, block), if height == limits.Head then "head" else "chest"))
					break
				end
			end
		end
	end

	local bounds = MapQuery.getBounds(map)
	if bounds == nil then
		table.insert(issues, "the map has no MapBounds part")
	else
		for rank, point in stand do
			local at = feet[rank] or point
			if not inside(bounds, at, true) then
				table.insert(issues, string.format("%s: the stand point %s is outside MapBounds", RANKS[rank] or ("#" .. rank), fmt(at)))
			end
		end
		if not inside(bounds, eye, false) then
			table.insert(issues, string.format("the end camera %s is outside the MapBounds footprint", fmt(eye)))
		end
	end

	-- notes: the push-in's start pose
	local start = startCamera(frame, cameraCfg).Position
	local firstFeet = feet[1] or stand[1]
	if firstFeet ~= nil then
		local room = blocker(probe, firstFeet + UP * limits.Chest, start, limits.CameraRoom)
		if room ~= nil then
			table.insert(notes, string.format("the push-in starts at %s behind %s", fmt(start), nameOf(map, room)))
		end
	end
	for rank, point in stand do
		local base = feet[rank] or point
		local block = blocker(probe, start, base + UP * limits.Head, limits.SightMargin)
		if block ~= nil then
			table.insert(notes, string.format("the push-in's first frames see the %s through %s", RANKS[rank] or ("#" .. rank), nameOf(map, block)))
		end
	end
	if bounds ~= nil and not inside(bounds, start, false) then
		table.insert(notes, string.format("the push-in starts outside the MapBounds footprint %s", fmt(start)))
	end

	result.Ok = #issues == 0
	return result
end

return Top3Spots
