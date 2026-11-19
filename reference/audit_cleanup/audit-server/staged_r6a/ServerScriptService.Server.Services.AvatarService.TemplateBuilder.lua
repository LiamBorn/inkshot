--!strict
--[[
	TemplateBuilder — turns a HumanoidDescription into a sanitised, normalised R15 avatar template
	(private helper of AvatarService, Chat 18B; DevTools and specs use it too).

	Pipeline (build): clamp the description's scales -> Players:CreateHumanoidModelFromDescriptionAsync
	(yields) -> sanitise (no scripts, sounds, effects, force fields; parts can never touch gameplay;
	no name/health display, inert Humanoid) -> normalise the body height with Model:ScaleTo ->
	drop back items and absurdly large accessories -> finalise (anchored body parts with disabled
	joints so clients place every part directly, welded accessories, attributes).
	Everything except build() is synchronous and works on any model (the Mannequin, spec fixtures).
]]

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AvatarConfig = require(ReplicatedStorage.Shared.Config.AvatarConfig)
local AvatarRig = require(ReplicatedStorage.Shared.Characters.AvatarRig)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Mannequin = require(ReplicatedStorage.Shared.Characters.Mannequin)
local RigContract = require(ReplicatedStorage.Shared.Characters.RigContract)

type Skeleton = AvatarRig.Skeleton

export type Kind = "Player" | "Bot" | "Default"
-- "Friend" (Chat 36): a bot wearing the avatar of a present human's friend (AvatarService/Wardrobe).
export type Source = "Description" | "Random" | "Friend" | "Generated" | "Mannequin"

export type Info = {
	CombatantId: number,
	UserId: number,
	Kind: Kind,
	Source: Source,
	Rig: ("R6" | "R15")?, -- (2026-11-08, reference/avatar_r6) nil = R15
}

local TemplateBuilder = {}

local ATTR = RigContract.TemplateAttributes
local SCALE_PROPERTIES = { "HeightScale", "WidthScale", "DepthScale", "HeadScale", "BodyTypeScale", "ProportionScale" }

-- Nothing that runs, sounds, emits, lights, collides by itself or shows UI survives the sanitiser.
local REMOVED_CLASSES = {
	"LuaSourceContainer", -- Script, LocalScript, ModuleScript (Animate, Health, ...)
	"Sound",
	"ForceField",
	"ParticleEmitter",
	"Fire",
	"Smoke",
	"Sparkles",
	"Trail",
	"Beam",
	"Light",
	"BillboardGui",
	"SurfaceGui",
	"ClickDetector",
	"ProximityPrompt",
	"DragDetector",
	"Tool",
	"BodyMover",
	"Explosion",
	"Animator",
	"AnimationController",
	"Dialog",
}

local function isRemovedClass(instance: Instance): boolean
	for _, className in REMOVED_CLASSES do
		if instance:IsA(className) then
			return true
		end
	end
	return false
end

local function visualGroupRegistered(): boolean
	local ok, registered = pcall(PhysicsService.IsCollisionGroupRegistered, PhysicsService, Keys.CollisionGroups.CharacterVisual)
	return ok and registered == true
end

--[[
	Clamps the description's body scales to AvatarConfig.Scales (in place). Returns the names of the
	properties that changed.
]]
function TemplateBuilder.clampDescription(description: HumanoidDescription): { string }
	local changed: { string } = {}
	local target = description :: any
	for _, name in SCALE_PROPERTIES do
		local range = (AvatarConfig.Scales :: any)[name]
		local value = target[name]
		if type(value) == "number" and range then
			local clamped = math.clamp(value, range.Min, range.Max)
			if clamped ~= value then
				target[name] = clamped
				table.insert(changed, name)
			end
		end
	end
	return changed
end

local ANIMATION_PROPERTIES = {
	"ClimbAnimation",
	"FallAnimation",
	"IdleAnimation",
	"JumpAnimation",
	"MoodAnimation",
	"RunAnimation",
	"SwimAnimation",
	"WalkAnimation",
}

--[[
	Removes the description's animation packages and emotes (in place). The puppets are animated by our
	procedural layers, never by Roblox animations, and some catalog animation ids make
	CreateHumanoidModelFromDescription log "should reference a Folder Instance named R15Anim".
	Returns the names of the properties that changed.
]]
function TemplateBuilder.stripAnimations(description: HumanoidDescription): { string }
	local changed: { string } = {}
	local target = description :: any
	for _, name in ANIMATION_PROPERTIES do
		local value = target[name]
		if type(value) == "number" and value ~= 0 then
			target[name] = 0
			table.insert(changed, name)
		end
	end
	pcall(function()
		description:SetEquippedEmotes({})
		description:SetEmotes({})
	end)
	return changed
end

--[[
	A plain generated avatar (bots, the Default template, players whose avatar cannot be fetched):
	skin head and arms, a coloured shirt and trousers, picked deterministically from `seed`.
]]
function TemplateBuilder.generatedColors(seed: number): Mannequin.Colors
	local rng = Random.new(seed)
	local palette = AvatarConfig.Generated
	return {
		Skin = palette.Skin[rng:NextInteger(1, #palette.Skin)],
		Shirt = palette.Shirt[rng:NextInteger(1, #palette.Shirt)],
		Pants = palette.Pants[rng:NextInteger(1, #palette.Pants)],
	}
end

function TemplateBuilder.generatedDescription(seed: number): HumanoidDescription
	local colors = TemplateBuilder.generatedColors(seed)
	local description = Instance.new("HumanoidDescription")
	description.HeadColor = colors.Skin :: Color3
	description.LeftArmColor = colors.Skin :: Color3
	description.RightArmColor = colors.Skin :: Color3
	description.TorsoColor = colors.Shirt :: Color3
	description.LeftLegColor = colors.Pants :: Color3
	description.RightLegColor = colors.Pants :: Color3
	return description
end

-- Accessory asset ids of a description (rigid and layered), sorted ascending.
function TemplateBuilder.accessoryIds(description: HumanoidDescription): { number }
	local ids: { number } = {}
	local ok, list = pcall(function()
		return description:GetAccessories(true)
	end)
	if ok and type(list) == "table" then
		for _, entry in list do
			local id = if type(entry) == "table" then entry.AssetId else nil
			if type(id) == "number" and id > 0 then
				table.insert(ids, id)
			end
		end
	end
	table.sort(ids)
	return ids
end

--[[
	(2026-11-08, R6) Removes the layered clothing from a description (in place): R6 bodies have no cages, so it would hang
	undeformed. Rigid accessories stay. Returns how many items were removed.
]]
function TemplateBuilder.dropLayered(description: HumanoidDescription): number
	local ok, list = pcall(function()
		return description:GetAccessories(false)
	end)
	if not ok or type(list) ~= "table" then
		return 0
	end
	local kept = {}
	for _, entry in list do
		if type(entry) == "table" and entry.IsLayered == false then
			table.insert(kept, entry)
		end
	end
	if #kept == #list then
		return 0
	end
	pcall(function()
		description:SetAccessories(kept, false)
	end)
	return #list - #kept
end

local function configureHumanoid(humanoid: Humanoid)
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.NameDisplayDistance = 0
	humanoid.HealthDisplayDistance = 0
	humanoid.EvaluateStateMachine = false
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	humanoid.AutoRotate = false
	-- Keep the normalised size: the Humanoid must never rescale parts from its scale values.
	humanoid.AutomaticScalingEnabled = false
end

--[[
	Removes everything that is not visual and makes every part inert (CanCollide/CanQuery/CanTouch
	false, massless). Returns how many instances were removed.
]]
function TemplateBuilder.sanitize(model: Model): number
	local removed = 0
	for _, descendant in model:GetDescendants() do
		if descendant:IsDescendantOf(model) and isRemovedClass(descendant) then
			descendant:Destroy()
			removed += 1
		end
	end
	local group = visualGroupRegistered()
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CanCollide = false
			descendant.CanQuery = false
			descendant.CanTouch = false
			descendant.Massless = true
			if group then
				descendant.CollisionGroup = Keys.CollisionGroups.CharacterVisual
			end
		elseif descendant:IsA("Humanoid") then
			configureHumanoid(descendant)
		end
	end
	return removed
end

--[[
	Scales the whole model (Model:ScaleTo) so its body is `bodyHeight` studs tall. Returns the new
	skeleton and the factor, or nil and a reason (not an avatar, implausible measurements).
]]
function TemplateBuilder.normalize(model: Model, bodyHeight: number): (Skeleton?, number, string?)
	local skeleton, why = AvatarRig.describe(model)
	if skeleton == nil then
		return nil, 1, why
	end
	local measured = skeleton.BodyHeight
	if measured < AvatarConfig.MinMeasuredHeight or measured > AvatarConfig.MaxMeasuredHeight then
		return nil, 1, string.format("implausible body height %.2f", measured)
	end
	local factor = bodyHeight / measured
	if math.abs(factor - 1) > 1e-4 then
		model:ScaleTo(model:GetScale() * factor)
		skeleton, why = AvatarRig.describe(model)
		if skeleton == nil then
			return nil, factor, why
		end
	end
	return skeleton, factor, nil
end

-- Height of the head's top above the soles.
local function headTop(skeleton: Skeleton): number
	local index = skeleton.PartIndex.Head
	if index == nil then
		return skeleton.BodyHeight
	end
	local _, high = AvatarRig.boxExtents(skeleton.Rest[index], skeleton.Parts[index].Size)
	return high + skeleton.FeetOffset
end

--[[
	Removes back items (the ink tank's place), accessories that are absurdly large or far from the
	body (AvatarConfig.Accessories) and accessories that are not welded to the body. Returns
	(dropped count, highest remaining point above the soles).
]]
function TemplateBuilder.dropAccessories(model: Model, skeleton: Skeleton): (number, number)
	local limits = AvatarConfig.Accessories
	local dropTypes: { [string]: boolean } = {}
	for _, name in limits.DropTypes do
		dropTypes[name] = true
	end
	local top = skeleton.BodyHeight
	local head = headTop(skeleton)
	local placed: { [Instance]: boolean } = {}
	local dropped = 0
	for _, placement in AvatarRig.accessoryPlacements(model, skeleton) do
		placed[placement.Accessory] = true
		local accessory = placement.Accessory
		local size = placement.Handle.Size
		local low, high, reach = AvatarRig.boxExtents(AvatarRig.accessoryRest(skeleton, placement), size)
		low += skeleton.FeetOffset
		high += skeleton.FeetOffset
		local drop = dropTypes[accessory.AccessoryType.Name] == true
			or math.max(size.X, size.Y, size.Z) > limits.MaxSize
			or high > head + limits.MaxAboveHead
			or reach > limits.MaxReach
			or low < -limits.MaxBelowFeet
		if drop then
			accessory:Destroy()
			dropped += 1
		else
			top = math.max(top, high)
		end
	end
	for _, child in model:GetChildren() do
		if child:IsA("Accessory") and not placed[child] then
			child:Destroy()
			dropped += 1
		end
	end
	return dropped, top
end

--[[
	Gives every accessory exactly one kinematic Weld to its body part (Roblox builds some with a Weld
	plus a physics RigidConstraint, others could come with only a constraint): welded handles follow
	their anchored body part exactly when clients move it. Returns how many accessories were re-welded.
]]
function TemplateBuilder.weldAccessories(model: Model, skeleton: Skeleton): number
	local count = 0
	for _, placement in AvatarRig.accessoryPlacements(model, skeleton) do
		local handle = placement.Handle
		for _, descendant in handle:GetDescendants() do
			if descendant:IsA("JointInstance") or descendant:IsA("WeldConstraint") or descendant:IsA("RigidConstraint") then
				descendant:Destroy()
			end
		end
		local weld = Instance.new("Weld")
		weld.Name = "AccessoryWeld"
		weld.Part0 = handle
		weld.Part1 = skeleton.Parts[placement.Part]
		weld.C0 = CFrame.identity
		weld.C1 = placement.Offset
		weld.Parent = handle
		count += 1
	end
	return count
end

--[[
	Destroys parts that are neither body parts nor attached to one through welds/joints (they would
	fall out of an anchored clone).
]]
function TemplateBuilder.removeLooseParts(model: Model, skeleton: Skeleton): number
	local keep: { [BasePart]: boolean } = {}
	for _, part in skeleton.Parts do
		keep[part] = true
	end
	local links: { { BasePart } } = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("JointInstance") or descendant:IsA("WeldConstraint") then
			local joint = descendant :: any
			local part0, part1 = joint.Part0, joint.Part1
			if part0 and part1 then
				table.insert(links, { part0, part1 })
			end
		elseif descendant:IsA("Constraint") then
			local a0, a1 = descendant.Attachment0, descendant.Attachment1
			local part0 = if a0 then a0.Parent else nil
			local part1 = if a1 then a1.Parent else nil
			if part0 and part1 and part0:IsA("BasePart") and part1:IsA("BasePart") then
				table.insert(links, { part0, part1 })
			end
		end
	end
	local grew = true
	while grew do
		grew = false
		for _, link in links do
			local a, b = link[1], link[2]
			if keep[a] and not keep[b] then
				keep[b] = true
				grew = true
			elseif keep[b] and not keep[a] then
				keep[a] = true
				grew = true
			end
		end
	end
	local removed = 0
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") and descendant:IsDescendantOf(model) and not keep[descendant] then
			descendant:Destroy()
			removed += 1
		end
	end
	return removed
end

export type Measures = {
	Scale: number,
	TopHeight: number,
	AccessoryIds: { number },
	Dropped: number,
}

--[[
	Last step: body parts anchored with their joints (Motor6Ds / AnimationConstraints) disabled —
	clients place each part — accessories welded and unanchored, physics-only constraints removed,
	attributes written (Ready last).
]]
function TemplateBuilder.finalize(model: Model, skeleton: Skeleton, info: Info, measures: Measures)
	local body: { [BasePart]: boolean } = {}
	for _, part in skeleton.Parts do
		body[part] = true
	end
	for _, descendant in model:GetDescendants() do
		if descendant:IsDescendantOf(model) then
			if descendant:IsA("AnimationConstraint") then
				descendant.Enabled = false
			elseif descendant:IsA("Constraint") or descendant:IsA("NoCollisionConstraint") then
				descendant:Destroy() -- ball sockets, accessory rigid constraints: physics only
			end
		end
	end
	local partCount, accessoryCount = 0, 0
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = body[descendant] == true
			partCount += 1
		elseif descendant:IsA("Motor6D") then
			descendant.Enabled = false
		elseif descendant:IsA("Accessory") then
			accessoryCount += 1
		end
	end
	local root = skeleton.Parts[1]
	root.Transparency = 1
	model.PrimaryPart = root
	model.Name = if info.Kind == "Default" then RigContract.DefaultTemplateName else tostring(info.CombatantId)
	local ids: { string } = {}
	for _, id in measures.AccessoryIds do
		table.insert(ids, tostring(id))
	end
	model:SetAttribute(ATTR.CombatantId, info.CombatantId)
	model:SetAttribute(ATTR.UserId, info.UserId)
	model:SetAttribute(ATTR.Kind, info.Kind)
	model:SetAttribute(ATTR.Source, info.Source)
	model:SetAttribute(ATTR.PartCount, partCount)
	model:SetAttribute(ATTR.BodyHeight, skeleton.BodyHeight)
	model:SetAttribute(ATTR.TopHeight, measures.TopHeight)
	model:SetAttribute(ATTR.FeetOffset, skeleton.FeetOffset)
	model:SetAttribute(ATTR.Scale, measures.Scale)
	model:SetAttribute(ATTR.AccessoryIds, table.concat(ids, ","))
	model:SetAttribute(ATTR.AccessoryCount, accessoryCount)
	model:SetAttribute(ATTR.DroppedAccessories, measures.Dropped)
	model:SetAttribute(ATTR.RigType, skeleton.Rig) -- (2026-11-08)
	model:SetAttribute(ATTR.Ready, true)
end

--[[
	Sanitises, normalises and finalises a freshly built avatar model (synchronous). On failure the
	model is destroyed and nil + reason returned.
]]
function TemplateBuilder.prepare(model: Model, info: Info, accessoryIds: { number }): (Model?, string?)
	TemplateBuilder.sanitize(model)
	local skeleton, scale, why = TemplateBuilder.normalize(model, AvatarConfig.BodyHeight)
	if skeleton == nil then
		model:Destroy()
		return nil, why
	end
	local missing = AvatarRig.missingParts(skeleton)
	if #missing > 0 then
		model:Destroy()
		return nil, "missing body parts: " .. table.concat(missing, ", ")
	end
	TemplateBuilder.weldAccessories(model, skeleton)
	local dropped, top = TemplateBuilder.dropAccessories(model, skeleton)
	TemplateBuilder.removeLooseParts(model, skeleton)
	TemplateBuilder.finalize(model, skeleton, info, {
		Scale = scale,
		TopHeight = top,
		AccessoryIds = accessoryIds,
		Dropped = dropped,
	})
	return model, nil
end

--[[
	(yields) Builds a template from `description` (not modified: a clamped copy is used). Returns the
	template (not parented) or nil + reason.
]]
function TemplateBuilder.build(description: HumanoidDescription, info: Info): (Model?, string?)
	local work = description:Clone()
	TemplateBuilder.clampDescription(work)
	TemplateBuilder.stripAnimations(work)
	-- (2026-11-08, user request; reference/avatar_r6) info.Rig picks the body (AvatarService: RigChoice)
	local rigType = if info.Rig == "R6" then Enum.HumanoidRigType.R6 else Enum.HumanoidRigType.R15
	if info.Rig == "R6" then
		TemplateBuilder.dropLayered(work)
	end
	local ids = TemplateBuilder.accessoryIds(work)
	local ok, result = pcall(Players.CreateHumanoidModelFromDescriptionAsync, Players, work, rigType) -- (audit 2026-11-13, round 5: server_meta#53)
	work:Destroy()
	if not ok then
		return nil, "CreateHumanoidModelFromDescription failed: " .. tostring(result)
	end
	if typeof(result) ~= "Instance" or not (result :: Instance):IsA("Model") then
		return nil, "CreateHumanoidModelFromDescription returned no model"
	end
	return TemplateBuilder.prepare(result :: Model, info, ids)
end

-- Last resort that never fails and never yields: the code-built Mannequin in generated colours.
function TemplateBuilder.buildMannequin(info: Info, seed: number): Model
	local model = Mannequin.build(TemplateBuilder.generatedColors(seed))
	local template, why = TemplateBuilder.prepare(model, info, {})
	if template == nil then
		error("TemplateBuilder.buildMannequin: " .. tostring(why), 2)
	end
	return template
end

return table.freeze(TemplateBuilder)
