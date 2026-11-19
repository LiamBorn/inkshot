--!strict
--[[
	PoseSheet — Edit-mode visual check of the character puppets (DevTools only).

	Builds a row of REAL client puppets (CharacterVisualController/Puppet + PuppetAnimator, kid form
	= an avatar template retargeted by AvatarRig) and simulates each one for a short scripted
	scenario against a fake gameplay root (a Ball collider like the real one; same code path as a
	playtest), freezing it at a key moment: idle, run, jump, fall, landing squash, aim, throw, dodge
	roll, special, victory, defeat, mid transform, squid idle/hop/air, swim (local ghost and remote
	mound) and wall swim. Everything lives in Workspace.Chat18_PoseSheet; call Clear() when done
	(the place is Team Create).

	Usage (Edit mode, holding the Studio lock):
		local DevTools = game:GetService("ServerStorage").DevTools
		local FreshRequire = loadstring(DevTools.FreshRequire.Source, "=FreshRequire")()
		local PoseSheet = FreshRequire.new():Require(DevTools.CharacterBuilders.PoseSheet)
		return PoseSheet.Build({ Origin = CFrame.new(0, 400, 0) })   -- ... screenshots ... PoseSheet.Clear()
	Options.Template: any R15 avatar template (default: the code-built Mannequin).
	Owner: Chat 18 / 18B.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local CharacterVisualConfig = require(ReplicatedStorage.Shared.Config.CharacterVisualConfig)
local Mannequin = require(ReplicatedStorage.Shared.Characters.Mannequin)
local Puppet = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.Puppet)

type Puppet = Puppet.Puppet

local ID = CharacterState.Id
local COLORS = CharacterVisualConfig.Colors
local FOLDER_NAME = "Chat18_PoseSheet"
local DT = 1 / 60
local ROOT_Y = CharacterRig.GetFeetOffset() -- gameplay root centre above the feet

export type Frame = {
	Time: number, -- seconds since the scenario started
	Root: CFrame, -- where the scenario wants the root (relative to the slot, feet at y = 0)
	State: number,
	IsLocal: boolean?,
}

export type Scenario = {
	Name: string,
	Duration: number, -- simulated seconds (the pose is the last frame)
	Wall: boolean?, -- put a wall in front of the slot
	Setup: ((Puppet) -> ())?,
	Frame: (t: number, puppet: Puppet) -> Frame,
}

local PoseSheet = {}

local function still(state: number): (t: number, puppet: Puppet) -> Frame
	return function(t: number): Frame
		return { Time = t, Root = CFrame.new(0, ROOT_Y, 0), State = state }
	end
end

-- Moves along -Z so that the scenario ends at the slot.
local function moving(state: number, speed: number, duration: number, local_: boolean?): (t: number, puppet: Puppet) -> Frame
	return function(t: number): Frame
		local z = speed * (duration - t)
		return { Time = t, Root = CFrame.new(0, ROOT_Y, z), State = state, IsLocal = local_ }
	end
end

-- Ballistic jump with INKWAVE gravity (100 studs/s^2) launched at `launchAt` into `state`.
local function arc(vy0: number, launchAt: number, state: number): (t: number, puppet: Puppet) -> Frame
	return function(t: number): Frame
		local airT = t - launchAt
		if airT < 0 then
			return { Time = t, Root = CFrame.new(0, ROOT_Y, 0), State = ID.KidGround }
		end
		local y = math.max(0, vy0 * airT - 50 * airT * airT)
		return { Time = t, Root = CFrame.new(0, ROOT_Y + y, 0), State = state }
	end
end

-- stylua: ignore
PoseSheet.Scenarios = {
	{ Name = "Idle", Duration = 1.2, Frame = still(ID.KidGround) },
	{ Name = "Run", Duration = 1.13, Frame = moving(ID.KidGround, 24, 1.13) },
	{ Name = "JumpRise", Duration = 1.0, Frame = arc(33.6, 0.85, ID.KidAir) },
	{ Name = "Fall", Duration = 1.0, Frame = function(t: number): Frame
		local fallT = math.max(0, t - 0.5)
		return { Time = t, Root = CFrame.new(0, ROOT_Y + 20 - 50 * fallT * fallT, 0), State = if t < 0.5 then ID.KidGround else ID.KidAir }
	end },
	{ Name = "Land", Duration = 1.1, Frame = function(t: number): Frame
		-- falls from the apex of a jump and lands at 50 studs/s at t = 1.0
		local landAt = 1.0
		local tau = math.min(landAt - t, 0.5)
		if tau > 0 then
			return { Time = t, Root = CFrame.new(0, ROOT_Y + 50 * tau - 50 * tau * tau, 0), State = if t < 0.4 then ID.KidGround else ID.KidAir }
		end
		return { Time = t, Root = CFrame.new(0, ROOT_Y, 0), State = ID.KidGround }
	end },
	{ Name = "Aim", Duration = 0.6, Setup = function(p: Puppet)
		p.AimPitch = 0.3
	end, Frame = function(t: number, p: Puppet): Frame
		if math.floor(t / 0.1) ~= math.floor((t - DT) / 0.1) then
			p.Animator:PlayAction("Fire")
		end
		return { Time = t, Root = CFrame.new(0, ROOT_Y, 0), State = ID.KidGround }
	end },
	{ Name = "Throw", Duration = 0.5, Setup = function(p: Puppet)
		p.Animator:PlayAction("ThrowWindup")
	end, Frame = still(ID.KidGround) },
	{ Name = "DodgeRoll", Duration = 0.65, Frame = function(t: number): Frame
		local rollStart = 0.5
		local state = if t >= rollStart then ID.DodgeRoll else ID.KidGround
		local z = if t >= rollStart then -37 * (t - rollStart) else 0
		return { Time = t, Root = CFrame.new(0, ROOT_Y, z + 5.5), State = state }
	end },
	{ Name = "Special", Duration = 0.8, Frame = function(t: number): Frame
		local rise = math.max(0, t - 0.4)
		return { Time = t, Root = CFrame.new(0, ROOT_Y + 30 * rise, 0), State = if t >= 0.4 then ID.SpecialLocked else ID.KidGround }
	end },
	{ Name = "Flinch", Duration = 0.37, Frame = function(t: number, p: Puppet): Frame
		if t >= 0.3 and t - DT < 0.3 then
			p.Animator:PlayAction("Flinch", { Amount = 70 })
		end
		return { Time = t, Root = CFrame.new(0, ROOT_Y, 0), State = ID.KidGround }
	end },
	{ Name = "EnemyInk", Duration = 1.0, Frame = still(ID.KidEnemyInk) },
	{ Name = "Respawn", Duration = 0.555, Frame = function(t: number): Frame
		-- dead -> respawning -> alive at t = 0.5: the pop (rising out of the ground) + spawn flash
		local state = if t < 0.3 then ID.Dead elseif t < 0.5 then ID.Respawning else ID.KidGround
		return { Time = t, Root = CFrame.new(0, ROOT_Y, 0), State = state }
	end },
	{ Name = "Death", Duration = 0.5, Frame = function(t: number): Frame
		return { Time = t, Root = CFrame.new(0, ROOT_Y, 0), State = if t < 0.3 then ID.KidGround else ID.Dead }
	end },
	{ Name = "Victory", Duration = 0.4, Setup = function(p: Puppet)
		p.Animator:SetEmote("Victory")
	end, Frame = still(ID.KidGround) },
	{ Name = "Defeat", Duration = 1.0, Setup = function(p: Puppet)
		p.Animator:SetEmote("Defeat")
	end, Frame = still(ID.KidGround) },
	{ Name = "MidTransform", Duration = 0.56, Frame = function(t: number): Frame
		return { Time = t, Root = CFrame.new(0, ROOT_Y, 0), State = if t >= 0.5 then ID.SquidDry else ID.KidGround }
	end },
	{ Name = "SquidIdle", Duration = 1.0, Frame = still(ID.SquidDry) },
	{ Name = "SquidHop", Duration = 1.125, Frame = moving(ID.SquidDry, 11.6, 1.125) },
	{ Name = "SquidAir", Duration = 1.0, Frame = function(t: number): Frame
		local airT = math.max(0, t - 0.82)
		local y = 37.6 * airT - 50 * airT * airT
		return { Time = t, Root = CFrame.new(0, ROOT_Y + y, 30 * (1 - t)), State = if t >= 0.82 then ID.SquidAir else ID.SquidSwimming }
	end },
	{ Name = "SwimGhost", Duration = 1.0, Frame = moving(ID.SquidSwimming, 40, 1.0, true) },
	{ Name = "SwimRemote", Duration = 1.0, Frame = moving(ID.SquidSwimming, 40, 1.0) },
	{ Name = "WallSwim", Duration = 1.0, Wall = true, Frame = function(t: number): Frame
		local climbT = math.max(0, t - 0.4)
		return { Time = t, Root = CFrame.new(0, ROOT_Y + 20 * climbT, 0), State = if t >= 0.4 then ID.SquidWallSwimming else ID.SquidDry }
	end },
} :: { Scenario }

function PoseSheet.Clear(): boolean
	local existing = Workspace:FindFirstChild(FOLDER_NAME)
	if existing then
		existing:Destroy()
	end
	return Workspace:FindFirstChild(FOLDER_NAME) == nil
end

export type BuildOptions = {
	Origin: CFrame?, -- first slot (feet), row extends along +X
	Spacing: number?,
	Colors: { Color3 }?, -- one row per colour (default lime and magenta)
	Only: { string }?, -- scenario names to build (default all)
	Template: Model?, -- avatar template for the kid form (default: a Mannequin)
}

--[[
	Builds the sheet. Returns a summary with each slot's world position (for camera placement).
	Each row faces -Z (toward a camera placed at negative Z it shows its front).
]]
function PoseSheet.Build(options: BuildOptions?): string
	local opts: BuildOptions = options or {}
	PoseSheet.Clear()
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	folder.Parent = Workspace
	-- The template itself is never parented (puppets clone it).
	local template: Model = opts.Template or Mannequin.build()
	local origin = opts.Origin or CFrame.new(0, 400, 0)
	local spacing = opts.Spacing or 8
	local colors: { Color3 } = opts.Colors or { COLORS.FallbackInks[1], COLORS.FallbackInks[2] }
	local only: { [string]: boolean }? = nil
	if opts.Only then
		only = {}
		for _, name in opts.Only do
			(only :: { [string]: boolean })[name] = true
		end
	end

	local lines: { string } = {}
	for row, color in colors do
		local slot = 0
		for _, scenario in PoseSheet.Scenarios do
			if only and not only[scenario.Name] then
				continue
			end
			slot += 1
			local slotCFrame = origin * CFrame.new((slot - 1) * spacing, 0, (row - 1) * 14)
			local model = Instance.new("Model")
			model.Name = string.format("%d_%s", row, scenario.Name)
			model.Parent = folder
			local floor = Instance.new("Part")
			floor.Name = "Floor"
			floor.Anchored = true
			floor.Size = Vector3.new(spacing - 0.5, 1, 12)
			floor.CFrame = slotCFrame * CFrame.new(0, -0.5, 0)
			floor.Color = Color3.fromRGB(206, 209, 216)
			floor.Material = Enum.Material.SmoothPlastic
			floor.Parent = model
			if scenario.Wall then
				local wall = Instance.new("Part")
				wall.Name = "Wall"
				wall.Anchored = true
				wall.Size = Vector3.new(spacing - 0.5, 30, 1)
				wall.CFrame = slotCFrame * CFrame.new(0, 15, -2.4)
				wall.Color = color:Lerp(Color3.new(1, 1, 1), 0.1)
				wall.Material = Enum.Material.SmoothPlastic
				wall.Parent = model
			end
			local character = Instance.new("Model")
			character.Name = "FakeCharacter"
			local root = Instance.new("Part")
			root.Name = "HumanoidRootPart"
			root.Shape = Enum.PartType.Ball
			root.Anchored = true
			root.CanCollide = false
			root.CanQuery = false
			root.Transparency = 1
			root.Size = CharacterRig.GetColliderSize()
			root.Parent = character
			character.Parent = model

			local puppet = Puppet.new()
			puppet:Assign(row * 100 + slot, ID.KidGround)
			puppet:SetTemplate(template)
			puppet:SetCharacter(character, root)
			puppet:SetInkColor(color)
			puppet.Model.Parent = model
			puppet.Animator:Reset(scenario.Frame(0, puppet).State)
			if scenario.Setup then
				(scenario.Setup :: (Puppet) -> ())(puppet)
			end

			local ctx: Puppet.FrameContext = {
				CameraPosition = slotCFrame.Position,
				QualityScale = 1,
				Parts = {},
				CFrames = {},
				Count = 0,
			}
			local steps = math.max(1, math.floor(scenario.Duration / DT + 0.5))
			local events: { string } = {}
			for step = 0, steps do
				local t = step * DT
				local frame = scenario.Frame(t, puppet)
				root.CFrame = slotCFrame * frame.Root
				puppet.StateId = frame.State
				puppet.IsLocal = frame.IsLocal == true
				ctx.Count = 0
				table.clear(ctx.Parts)
				table.clear(ctx.CFrames)
				ctx.CameraPosition = root.Position
				for _, event in puppet:Step(DT, ctx) do
					if event == "Died" then
						local burst = puppet:GetBurstPosition() - slotCFrame.Position
						table.insert(events, string.format("Died(burst %.1f,%.1f,%.1f)", burst.X, burst.Y, burst.Z))
					else
						table.insert(events, event)
					end
				end
			end
			if ctx.Count > 0 then
				Workspace:BulkMoveTo(ctx.Parts, ctx.CFrames, Enum.BulkMoveMode.FireCFrameChanged)
			end
			local anim = puppet.Animator
			table.insert(
				lines,
				string.format(
					"%s: slot (%.0f, %.0f, %.0f) state=%s kid=%s squid=%s ghost=%s mound=%s flash=%s presence=%.2f stretch=%.2f events=%s",
					model.Name,
					slotCFrame.X,
					slotCFrame.Y,
					slotCFrame.Z,
					CharacterState.GetName(anim:GetStateId()),
					tostring(anim.KidVisible),
					tostring(anim.SquidVisible),
					tostring(anim.SquidGhost),
					tostring(anim.MoundVisible),
					tostring(anim.Flash),
					anim.KidPresence,
					anim.KidStretch,
					table.concat(events, ",")
				)
			)
		end
	end
	return table.concat(lines, "\n")
end

return PoseSheet
