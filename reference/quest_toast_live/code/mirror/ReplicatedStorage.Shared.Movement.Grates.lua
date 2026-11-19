--!strict
--[[
	Grates — INKWAVE's grate and rail level blocks (Reference/INKWAVE_Movement.md §3.6 "Special level
	blocks", §4.2; Chat 06B).

	  * Grate (tag Keys.Tags.Grate): kids stand on it; squids, ink, shots and the camera pass through
	    it; it is never inked. Squid probes and bodies skip it (INKWAVE skipGrates).
	  * Rail (tag Keys.Tags.Rail): a grate kids cannot walk through but can stand on. Kid feet snap to a
	    rail top that the footprint circle overlaps (RailProbe; INKWAVE _railFeet) and are eased back
	    onto its centre line (MovementCore). Rails count as dry (never inked).

	Mechanism: map authors tag the parts; at runtime the server puts every tagged part in Workspace in
	the Grate collision group (Watch). The kid collider and kid probes (CharacterRig Body group)
	collide with that group; the squid collider and squid probes (Squid group) do not; shot rays
	(Weapons/WorldQuery) and camera rays (GratePass group) pass through it; TurfGrid never registers
	or buries paint with it (Paint/SurfaceMapping via IsGrate).

	Pure queries (IsGrate, IsRail, RailProbe) work on both sides; Watch is server only.
	Owner: Chat 06B.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local CharacterRig = require(script.Parent.CharacterRig)
local Types = require(script.Parent.MovementTypes)

local GRATE_TAG = Keys.Tags.Grate
local RAIL_TAG = Keys.Tags.Rail
local GRATE_GROUP = Keys.CollisionGroups.Grate
local MIN_TOP_UP = 0.7 -- a rail's top must face up (UpVector.Y) to be stood on

local Grates = {}

-- True for grates and rails: tagged, or already in the Grate collision group.
function Grates.IsGrate(instance: Instance): boolean
	if not instance:IsA("BasePart") then
		return false
	end
	return instance:HasTag(GRATE_TAG) or instance:HasTag(RAIL_TAG) or instance.CollisionGroup == GRATE_GROUP
end

function Grates.IsRail(instance: Instance): boolean
	return instance:IsA("BasePart") and instance:HasTag(RAIL_TAG)
end

-- Puts a grate/rail part in the Grate collision group (server; no-op until the group exists).
function Grates.Apply(part: BasePart): boolean
	if part.CollisionGroup == GRATE_GROUP then
		return true
	end
	if not CharacterRig.IsGroupRegistered(GRATE_GROUP) then
		return false
	end
	part.CollisionGroup = GRATE_GROUP
	return true
end

-- Applies the group to every tagged part currently in Workspace. Returns how many parts are grates.
function Grates.ApplyAll(): number
	local count = 0
	for _, tag in { GRATE_TAG, RAIL_TAG } do
		for _, instance in CollectionService:GetTagged(tag) do
			if instance:IsA("BasePart") and instance:IsDescendantOf(Workspace) then
				Grates.Apply(instance)
				count += 1
			end
		end
	end
	return count
end

--[[
	Server: keeps every grate/rail in Workspace in the Grate collision group (now and whenever a tagged
	part appears, e.g. MapService cloning a map into Workspace). The property replicates, so clients'
	collisions and queries agree. Returns a function that stops watching.
]]
function Grates.Watch(): () -> ()
	local connections: { RBXScriptConnection } = {}
	local function consider(instance: Instance)
		if instance:IsA("BasePart") and instance:IsDescendantOf(Workspace) then
			Grates.Apply(instance)
		end
	end
	for _, tag in { GRATE_TAG, RAIL_TAG } do
		table.insert(connections, CollectionService:GetInstanceAddedSignal(tag):Connect(consider))
	end
	Grates.ApplyAll()
	return function()
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
	end
end

--------------------------------------------------------------------------------------------------
-- Rails (INKWAVE _railFeet)
--------------------------------------------------------------------------------------------------

-- Session-lifetime index of rail parts (lazily started by the first RailProbe; both sides).
local rails: { BasePart } = {}
local railIndex: { [BasePart]: number } = {}
local tracking = false

local function addRail(instance: Instance)
	if instance:IsA("BasePart") and railIndex[instance] == nil then
		table.insert(rails, instance)
		railIndex[instance] = #rails
	end
end

local function removeRail(instance: Instance)
	local index = railIndex[instance :: any]
	if index == nil then
		return
	end
	railIndex[instance :: any] = nil
	local last = rails[#rails]
	rails[index] = last
	rails[#rails] = nil
	if last ~= instance then
		railIndex[last] = index
	end
end

local function trackRails()
	if tracking then
		return
	end
	tracking = true
	for _, instance in CollectionService:GetTagged(RAIL_TAG) do
		addRail(instance)
	end
	CollectionService:GetInstanceAddedSignal(RAIL_TAG):Connect(addRail)
	CollectionService:GetInstanceRemovedSignal(RAIL_TAG):Connect(removeRail)
end

--[[
	Pure rail math for one Block rail: the top-surface point under `feet` when the footprint circle
	(`radius`) overlaps the rail's top rectangle and that top lies within [feet - down, feet + up].
	Returns (topY at the feet, up vector, offset from the centre line to the feet) or nil.
]]
function Grates.RailTopUnder(cframe: CFrame, size: Vector3, feet: Vector3, up: number, down: number, radius: number): (number?, Vector3?, Vector3?)
	local upVector = cframe.UpVector
	if upVector.Y < MIN_TOP_UP then
		return nil, nil, nil
	end
	local localFeet = cframe:PointToObjectSpace(feet)
	local hx, hy, hz = size.X / 2, size.Y / 2, size.Z / 2
	local cx = math.clamp(localFeet.X, -hx, hx)
	local cz = math.clamp(localFeet.Z, -hz, hz)
	local dx, dz = localFeet.X - cx, localFeet.Z - cz
	if dx * dx + dz * dz > radius * radius then
		return nil, nil, nil
	end
	local top = cframe:PointToWorldSpace(Vector3.new(cx, hy, cz))
	-- The top plane's height right under the feet (sloped rails too).
	local topY = top.Y - (upVector.X * (feet.X - top.X) + upVector.Z * (feet.Z - top.Z)) / upVector.Y
	local rise = topY - feet.Y
	if rise > up or rise < -down then
		return nil, nil, nil
	end
	-- Centre line = the long horizontal axis through the top.
	local lateral = if hx >= hz then Vector3.new(0, 0, localFeet.Z) else Vector3.new(localFeet.X, 0, 0)
	local world = cframe:VectorToWorldSpace(lateral)
	return topY, upVector, Vector3.new(world.X, 0, world.Z)
end

--[[
	The highest rail top under a kid's footprint circle within [feet - down, feet + up] (rails in
	Workspace only). Writes it into `out` and returns true, or returns false.
]]
function Grates.RailProbe(feet: Vector3, up: number, down: number, radius: number, out: Types.RailHit): boolean
	trackRails()
	if #rails == 0 then
		return false
	end
	local bestY = -math.huge
	local found = false
	for _, rail in rails do
		if rail.Parent == nil or not rail.CanCollide then
			continue
		end
		local size = rail.Size
		local position = rail.Position
		local reach = radius + 0.5 * size.Magnitude
		local fx, fz = feet.X - position.X, feet.Z - position.Z
		if fx * fx + fz * fz > reach * reach or not rail:IsDescendantOf(Workspace) then
			continue
		end
		local topY, normal, offset = Grates.RailTopUnder(rail.CFrame, size, feet, up, down, radius)
		if topY ~= nil and normal ~= nil and offset ~= nil and topY > bestY then
			bestY = topY
			found = true
			out.Position = Vector3.new(feet.X, topY, feet.Z)
			out.Normal = normal
			out.Instance = rail
			out.Offset = offset
		end
	end
	return found
end

-- For specs: the rails the probe currently knows.
function Grates.GetTrackedRails(): { BasePart }
	trackRails()
	return table.clone(rails)
end

return Grates
