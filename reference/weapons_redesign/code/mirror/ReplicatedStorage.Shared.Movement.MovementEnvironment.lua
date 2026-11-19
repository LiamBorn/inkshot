--!strict
--[[
	MovementEnvironment — the Roblox implementation of MovementTypes.Environment: workspace raycasts
	that see exactly what the character collider collides with (collision group of the body,
	RespectCanCollide, water ignored), excluding the given instances (the character itself).

	Used by CharacterDriver (client prediction, bots) and MovementValidationService (server samples).
	Ink (Chat 06): BindInk wires GroundRelation / WallRelation to a paint sampler — the client's
	PaintController replica or, for bots, TurfGridService — at the exact probe hit (part, position,
	normal): one cell lookup, like INKWAVE.
	Forms (Chat 06B): SetForm(form) switches the probes to the form's collision group
	(CharacterRig.GroupFor): kid probes stand on grates and rails, squid probes fall through them
	(INKWAVE skipGrates). RailProbe finds rail tops under a kid's footprint (Grates.RailProbe).
	Owner: Chat 03 (ink hooks: Chat 06; forms, grates and rails: Chat 06B).
]]

local Workspace = game:GetService("Workspace")

local CharacterRig = require(script.Parent.CharacterRig)
local Grates = require(script.Parent.Grates)
local Types = require(script.Parent.MovementTypes)

export type RobloxEnvironment = Types.Environment & {
	Params: RaycastParams,
	SetExclude: (exclude: { Instance }) -> (),
	Refresh: () -> (),
	ApplyForm: (form: Types.Form) -> (), -- the same function as SetForm (non-optional for direct callers)
	GetForm: () -> Types.Form,
}

-- What BindInk needs from a paint sample (Types/Paint.PaintSample is compatible).
export type InkSample = { OwnerId: number, WallSwimmable: boolean }
export type InkSampler = (part: BasePart, position: Vector3, normal: Vector3) -> InkSample

local MovementEnvironment = {}

--[[
	Ink relation of an owner for a viewer (ARCHITECTURE §7): 0 = Neutral, the viewer's own
	PaintOwnerId = Friendly, anything else = Hostile.
]]
function MovementEnvironment.RelationOf(ownerId: number, viewerOwnerId: number): Types.InkRelation
	local relation: Types.InkRelation = "Hostile"
	if ownerId == 0 then
		relation = "Neutral"
	elseif ownerId == viewerOwnerId then
		relation = "Friendly"
	end
	return relation
end

--[[
	Sets env.GroundRelation and env.WallRelation from a paint sampler. `relationOf(ownerId)` gives the
	relation for the simulated combatant (e.g. PaintController:GetRelation). Walls are "Friendly" only
	for own ink on a wall-swimmable face; anything that is not a BasePart is Neutral.
]]
function MovementEnvironment.BindInk(env: Types.Environment, sample: InkSampler, relationOf: (ownerId: number) -> Types.InkRelation)
	env.GroundRelation = function(instance: Instance?, position: Vector3, normal: Vector3): Types.InkRelation
		if instance == nil or not instance:IsA("BasePart") then
			return "Neutral"
		end
		return relationOf(sample(instance, position, normal).OwnerId)
	end
	env.WallRelation = function(instance: Instance?, position: Vector3, normal: Vector3): Types.InkRelation
		if instance == nil or not instance:IsA("BasePart") then
			return "Neutral"
		end
		local result = sample(instance, position, normal)
		local relation: Types.InkRelation = relationOf(result.OwnerId)
		if result.WallSwimmable then
			return relation
		end
		-- A face that cannot be swum is never Friendly (own ink there caps the climb like dry wall).
		return if relationOf(result.OwnerId) == "Hostile" then "Hostile" else "Neutral"
	end
end

function MovementEnvironment.new(exclude: { Instance }?): RobloxEnvironment
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude or {}
	params.IgnoreWater = true
	params.RespectCanCollide = true

	-- Probes see what the current form's collider collides with (not other characters, not visual
	-- parts; squids not grates). Until the server's groups exist (Edit-mode specs) they use Default.
	local form: Types.Form = "Kid"
	local applied: string? = nil
	local function refresh()
		local group = CharacterRig.GroupFor(if form == "Squid" then "Squid" else "Kid")
		if applied ~= group and CharacterRig.IsGroupRegistered(group) then
			params.CollisionGroup = group
			applied = group
		end
	end
	refresh()

	local function applyForm(newForm: Types.Form)
		local normalized: Types.Form = if newForm == "Squid" then "Squid" else "Kid"
		if normalized ~= form or applied == nil then
			form = normalized
			refresh()
		end
	end

	local env: RobloxEnvironment = {
		Params = params,
		Raycast = function(origin: Vector3, direction: Vector3): (Vector3?, Vector3?, Instance?)
			local result = Workspace:Raycast(origin, direction, params)
			if result == nil then
				return nil, nil, nil
			end
			return result.Position, result.Normal, result.Instance
		end,
		GroundRelation = nil,
		WallRelation = nil,
		SetForm = applyForm,
		RailProbe = function(feet: Vector3, up: number, down: number, radius: number, out: Types.RailHit): boolean
			if form == "Squid" then
				return false -- rails are grates: squids pass through
			end
			return Grates.RailProbe(feet, up, down, radius, out)
		end,
		SetExclude = function(list: { Instance })
			params.FilterDescendantsInstances = list
		end,
		Refresh = refresh,
		ApplyForm = applyForm,
		GetForm = function(): Types.Form
			return form
		end,
	}
	return env
end

return MovementEnvironment
