--!strict
--[[
	Benchmark — measures the per-frame cost of N real puppets (DevTools only, Chat 18 / 18B).

	Builds `Count` client Puppets whose kid form is an avatar template (options.Template, else a
	template found in ReplicatedStorage.Avatars — e.g. the player's own during a playtest — else the
	code-built Mannequin), on gameplay-shaped roots (Ball colliders) running circles with mixed
	kid/squid states, steps them `Frames` times at 60 Hz exactly like CharacterVisualController does
	(animator + pose + retarget + placement + one BulkMoveTo) and reports milliseconds per frame.
	Everything is created in Workspace.Chat18_Benchmark and destroyed before returning.

		local DevTools = game:GetService("ServerStorage").DevTools
		local FreshRequire = loadstring(DevTools.FreshRequire.Source, "=FreshRequire")()
		return FreshRequire.new():Require(DevTools.CharacterBuilders.Benchmark).Run({ Count = 8 })
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Mannequin = require(ReplicatedStorage.Shared.Characters.Mannequin)
local RigContract = require(ReplicatedStorage.Shared.Characters.RigContract)
local Puppet = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.Puppet)

type Puppet = Puppet.Puppet

local ID = CharacterState.Id
local DT = 1 / 60

export type Options = {
	Count: number?,
	Frames: number?,
	Distance: number?, -- camera distance from the group centre (LOD)
	Template: Model?, -- avatar template (default: see the header)
	KidOnly: boolean?, -- every puppet in a kid state (worst case for avatars)
}

local Benchmark = {}

local function findTemplate(): (Model?, string)
	local folder = ReplicatedStorage:FindFirstChild(RigContract.AvatarsFolderName)
	if folder then
		for _, child in folder:GetChildren() do
			if child:IsA("Model") and child.Name ~= RigContract.DefaultTemplateName and child:GetAttribute(RigContract.TemplateAttributes.Ready) == true then
				return child, child:GetFullName()
			end
		end
	end
	return nil, "Mannequin"
end

function Benchmark.Run(options: Options?): string
	local opts: Options = options or {}
	local count = opts.Count or 8
	local frames = opts.Frames or 240
	local distance = opts.Distance or 30
	local template = opts.Template
	local templateName = if template then template:GetFullName() else ""
	local ownMannequin: Model? = nil
	if template == nil then
		template, templateName = findTemplate()
	end
	if template == nil then
		ownMannequin = Mannequin.build()
		template = ownMannequin
	end
	local folder = Instance.new("Folder")
	folder.Name = "Chat18_Benchmark"
	folder.Parent = Workspace
	local origin = Vector3.new(0, 600, 0)
	local feetOffset = CharacterRig.GetFeetOffset()

	local puppets: { Puppet } = {}
	local roots: { Part } = {}
	local states = if opts.KidOnly
		then { ID.KidGround, ID.KidGround, ID.KidAir, ID.KidEnemyInk }
		else { ID.KidGround, ID.KidGround, ID.KidAir, ID.SquidDry, ID.SquidSwimming, ID.KidGround, ID.SquidDry, ID.KidEnemyInk }
	for index = 1, count do
		local character = Instance.new("Model")
		local root = Instance.new("Part")
		root.Name = "HumanoidRootPart"
		root.Shape = Enum.PartType.Ball
		root.Anchored = true
		root.CanCollide = false
		root.CanQuery = false
		root.Transparency = 1
		root.Size = CharacterRig.GetColliderSize()
		root.Parent = character
		character.Parent = folder
		local puppet = Puppet.new()
		local state = states[(index - 1) % #states + 1]
		puppet:Assign(index, state)
		puppet:SetTemplate(template)
		puppet:SetCharacter(character, root)
		puppet.StateId = state
		puppet:SetInkColor(Color3.fromRGB(255, 138, 20))
		puppet.Model.Parent = folder
		table.insert(puppets, puppet)
		table.insert(roots, root)
	end

	local parts: { BasePart } = {}
	local cframes: { CFrame } = {}
	local ctx: Puppet.FrameContext = {
		CameraPosition = origin + Vector3.new(0, 6, -distance),
		QualityScale = 1,
		Parts = parts,
		CFrames = cframes,
		Count = 0,
	}
	local animMs, moveMs = 0, 0
	local lastCount = 0
	local movedParts = 0
	for frame = 1, frames do
		local t = frame * DT
		for index, root in roots do
			local angle = t * 2 + index
			local radius = 6 + index
			local position = origin + Vector3.new(math.cos(angle) * radius, feetOffset, math.sin(angle) * radius)
			root.CFrame = CFrame.lookAt(position, position + Vector3.new(-math.sin(angle), 0, math.cos(angle)))
		end
		local started = os.clock()
		ctx.Count = 0
		for _, puppet in puppets do
			puppet:Step(DT, ctx)
		end
		for index = ctx.Count + 1, lastCount do
			parts[index] = nil
			cframes[index] = nil
		end
		lastCount = ctx.Count
		movedParts += ctx.Count
		local placed = os.clock()
		Workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
		local moved = os.clock()
		animMs += (placed - started) * 1000
		moveMs += (moved - placed) * 1000
	end

	for _, puppet in puppets do
		puppet:Destroy()
	end
	folder:Destroy()
	if ownMannequin then
		ownMannequin:Destroy()
	end
	return string.format(
		"%d puppets (%s) x %d frames at %d studs: animation %.3f ms/frame (%.1f us/puppet), BulkMoveTo %.3f ms/frame, %.0f parts/frame",
		count,
		templateName,
		frames,
		distance,
		animMs / frames,
		animMs / frames / count * 1000,
		moveMs / frames,
		movedParts / frames
	)
end

return Benchmark
