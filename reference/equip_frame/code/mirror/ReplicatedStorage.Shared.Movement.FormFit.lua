--!strict
--[[
	FormFit — room for the kid collider when a squid turns back into a kid (Chat 06B).

	The squid collider (CharacterRig: a 0.78-radius ball from 0.64 to 2.2 above the feet) fits where
	the kid capsule (radius 1.52 from 1.4 to 5.8) does not: under low gaps and grates, and closer to
	walls and low cover. Switching the kid capsule on inside geometry would make the Roblox solver pop
	the character out in an arbitrary direction, so the switch is prepared instead:

	  1. Headroom: a ray from the squid ball's centre (free space) up to the kid's top. A hit (low gap,
	     grate overhead) means no room: the character stays a squid (INKWAVE lets a kid stand inside a
	     ceiling; a physics engine cannot).
	  2. Push-out (INKWAVE's grounded push-out: horizontal only, at most 0.45 m per contact): rings of
	     horizontal rays from the axis at the kid capsule's heights measure how far walls and low cover
	     reach into the capsule; the deepest penetration per wall normal is summed into one horizontal
	     push of at most Body.FormFitMaxPush, keeping Body.FormFitSkin clearance.
	  3. Verification: the root is moved by the push and the exact kid pieces are overlap-tested
	     (GetPartsInPart, the kid collision group). Any overlap left: the move is undone and the
	     character stays a squid.

	The caller (CharacterDriver) runs this before the core step in which the form would change, so the
	collider switch that follows in the same step never starts inside geometry.

		local fit = FormFit.new(model, root)
		local ok, push = fit:TryKid()  -- on success the root has already been moved by `push`

	Owner: Chat 06B.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local CharacterRig = require(script.Parent.CharacterRig)

local BODY = PlayerConfig.Body
local KID = CharacterRig.GetFormExtents("Kid")
local SQUID = CharacterRig.GetFormExtents("Squid")
local FEET_OFFSET = CharacterRig.GetFeetOffset()
local SKIN = BODY.FormFitSkin
local MAX_PUSH = BODY.FormFitMaxPush

local RAY_COUNT = 8
-- A wall is hit by the ray closest to its normal at most 180/RAY_COUNT degrees off; lengthen the rays
-- so a wall inside the capsule is always seen.
local RAY_STRETCH = 1 / math.cos(math.pi / RAY_COUNT)
local MIN_NORMAL_FLAT = 0.3 -- hits whose normal is closer to vertical are ceilings/floors, not walls
local SAME_NORMAL_DOT = 0.95

local DIRECTIONS: { Vector3 } = {}
for index = 1, RAY_COUNT do
	local angle = (index - 1) * (2 * math.pi / RAY_COUNT)
	DIRECTIONS[index] = Vector3.new(math.cos(angle), 0, math.sin(angle))
end

-- The kid capsule: bottom ball centre (= the root centre) and top ball centre, above the feet.
local LOW_CENTRE = FEET_OFFSET
local HIGH_CENTRE = KID.Top - KID.Radius

local function capsuleRadiusAt(height: number): number
	local r = KID.Radius
	local below = LOW_CENTRE - height
	if below > 0 then
		return if below < r then math.sqrt(r * r - below * below) else 0
	end
	local above = height - HIGH_CENTRE
	if above > 0 then
		return if above < r then math.sqrt(r * r - above * above) else 0
	end
	return r
end

local function squidRadiusAt(height: number): number
	local centre = SQUID.Bottom + SQUID.Radius
	local d = math.abs(height - centre)
	return if d < SQUID.Radius then math.sqrt(SQUID.Radius * SQUID.Radius - d * d) else 0
end

--[[
	Ring heights (above the feet), from where the kid capsule becomes wider than the squid ball (below
	that, whatever the squid touches cannot reach into the kid) to just below the kid's top: denser
	where the capsule's radius changes fast. A wall hit at one ring may continue up to the next ring
	(low cover) or start just above the previous one (an overhang), so each ring demands the largest
	capsule radius of itself and its neighbours (Clearance): the push can only err on the generous side.
]]
type Ring = { Height: number, Radius: number, Clearance: number }
local RINGS: { Ring } = {}
do
	local heights: { number } = {}
	local start = KID.Bottom
	while start < LOW_CENTRE and capsuleRadiusAt(start) <= squidRadiusAt(start) do
		start += 0.05
	end
	for _, height in { start, (start + LOW_CENTRE) / 2, LOW_CENTRE - 0.5, LOW_CENTRE } do
		if height >= start and (#heights == 0 or height > heights[#heights] + 0.1) then
			table.insert(heights, height)
		end
	end
	for _, height in { (LOW_CENTRE + HIGH_CENTRE) / 2, HIGH_CENTRE, HIGH_CENTRE + 0.5, HIGH_CENTRE + 1, KID.Top - 0.1 } do
		if height > heights[#heights] + 0.1 then
			table.insert(heights, height)
		end
	end
	for index, height in heights do
		local radius = capsuleRadiusAt(height)
		local clearance = radius
		if index > 1 then
			clearance = math.max(clearance, capsuleRadiusAt(heights[index - 1]))
		end
		if index < #heights then
			clearance = math.max(clearance, capsuleRadiusAt(heights[index + 1]))
		end
		table.insert(RINGS, { Height = height, Radius = radius, Clearance = clearance })
	end
end

local FormFit = {}
FormFit.__index = FormFit

type Fields = {
	_model: Model,
	_root: BasePart,
	_rayParams: RaycastParams,
	_overlapParams: OverlapParams,
	_group: string?,
}

export type Fit = typeof(setmetatable({} :: Fields, FormFit))

-- Exposed for specs and the debug overlay.
FormFit.Rings = RINGS

function FormFit.new(model: Model, root: BasePart): Fit
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { model }
	rayParams.IgnoreWater = true
	rayParams.RespectCanCollide = true
	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	overlapParams.FilterDescendantsInstances = { model }
	overlapParams.RespectCanCollide = true
	overlapParams.MaxParts = 1
	local self = setmetatable({
		_model = model,
		_root = root,
		_rayParams = rayParams,
		_overlapParams = overlapParams,
		_group = nil,
	} :: Fields, FormFit)
	self:_refreshGroup()
	return self
end

-- Queries see what the kid collider collides with (world and grates; not characters).
function FormFit._refreshGroup(self: Fit)
	if self._group ~= nil then
		return
	end
	local group = CharacterRig.GroupFor("Kid")
	if CharacterRig.IsGroupRegistered(group) then
		self._group = group
		self._rayParams.CollisionGroup = group
		self._overlapParams.CollisionGroup = group
	end
end

function FormFit._overlaps(self: Fit): boolean
	local colliders = CharacterRig.FindFormColliders(self._root)
	local parts: { BasePart } = { self._root }
	if colliders ~= nil then
		if colliders.KidWaist ~= nil then
			table.insert(parts, colliders.KidWaist)
		end
		table.insert(parts, colliders.KidTop)
	end
	for _, part in parts do
		if #Workspace:GetPartsInPart(part, self._overlapParams) > 0 then
			return true
		end
	end
	return false
end

--[[
	Horizontal push that clears the kid capsule from walls around `feet`, or nil when the headroom
	ray hits something or the push would exceed FormFitMaxPush.
]]
function FormFit.MeasurePush(self: Fit, feet: Vector3): Vector3?
	self:_refreshGroup()
	local params = self._rayParams
	local start = feet + Vector3.new(0, SQUID.Bottom + SQUID.Radius, 0)
	local rise = KID.Top + SKIN - (SQUID.Bottom + SQUID.Radius)
	if Workspace:Raycast(start, Vector3.new(0, rise, 0), params) ~= nil then
		return nil
	end
	local normals: { Vector3 } = {}
	local depths: { number } = {}
	for _, ring in RINGS do
		local origin = feet + Vector3.new(0, ring.Height, 0)
		local reach = ring.Clearance + SKIN
		for _, direction in DIRECTIONS do
			local result = Workspace:Raycast(origin, direction * (reach * RAY_STRETCH), params)
			if result == nil then
				continue
			end
			local normal = result.Normal
			local flat = Vector3.new(normal.X, 0, normal.Z)
			local flatLength = flat.Magnitude
			if flatLength < MIN_NORMAL_FLAT then
				continue
			end
			local away = flat / flatLength
			-- Distance from the axis to the wall plane (through the hit, facing `away`).
			local distance = -(result.Position - origin):Dot(away)
			local depth = reach - distance
			if depth <= 0 then
				continue
			end
			local merged = false
			for index, known in normals do
				if known:Dot(away) > SAME_NORMAL_DOT then
					depths[index] = math.max(depths[index], depth)
					merged = true
					break
				end
			end
			if not merged then
				table.insert(normals, away)
				table.insert(depths, depth)
			end
		end
	end
	local push = Vector3.zero
	for index, normal in normals do
		push += normal * depths[index]
	end
	if push.Magnitude > MAX_PUSH then
		return nil
	end
	return push
end

--[[
	Makes room for the kid collider at the root's current position. Returns (true, push) when the kid
	capsule fits after moving the root horizontally by `push` (already applied), or (false, zero)
	when it does not (nothing moved).
]]
function FormFit.TryKid(self: Fit): (boolean, Vector3)
	local root = self._root
	if root.Parent == nil then
		return false, Vector3.zero
	end
	local feet = root.Position - Vector3.new(0, FEET_OFFSET, 0)
	local push = self:MeasurePush(feet)
	if push == nil then
		return false, Vector3.zero
	end
	local moved = push.Magnitude > 1e-4
	if moved then
		root.CFrame += push
	end
	if self:_overlaps() then
		if moved then
			root.CFrame -= push
		end
		return false, Vector3.zero
	end
	return true, if moved then push else Vector3.zero
end

return FormFit
