--!nocheck
--[[
	WA_DEVTOOL — DEV ONLY, never pushed into the place (walk anim + inspect polish, 2026-10-11).
	Edit-mode look checks of the kid run cycle (third person) with real Puppets posed through the real
	PuppetAnimator / KidPoser path, optionally with draft sources from the bridge injected first. Everything it makes
	is non-Archivable and lives in Workspace.WA_Preview (Tool.clear() removes it). Based on the gun-inspect build's
	A_DEVTOOL_InspectPreview.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local Tool = {}
local BRIDGE = "http://127.0.0.1:8851/"
local baseEnv = getfenv(1)

Tool.FOLDER = "WA_Preview"
Tool.TEMPLATE = "WA_Template"
Tool.DT = 1 / 60

function Tool.loader(drafts)
	local F = loadstring(ServerStorage.DevTools.FreshRequire.Source)()
	local loader = F.new()
	for _, item in drafts or {} do
		local module, file = item[1], item[2]
		local src = HttpService:GetAsync(BRIDGE .. file, true)
		local chunk = assert(loadstring(src, "=" .. file))
		setfenv(chunk, setmetatable({
			script = module,
			require = function(target)
				if typeof(target) == "Instance" and target:IsA("ModuleScript") then
					return loader:Require(target)
				end
				return require(target)
			end,
		}, { __index = baseEnv }))
		loader._cache[module] = { value = chunk() }
	end
	return loader
end

function Tool.folder()
	local folder = Workspace:FindFirstChild(Tool.FOLDER)
	if folder == nil then
		folder = Instance.new("Folder")
		folder.Name = Tool.FOLDER
		folder.Archivable = false
		folder.Parent = Workspace
	end
	return folder
end

function Tool.clear()
	local existing = Workspace:FindFirstChild(Tool.FOLDER)
	if existing then
		existing:Destroy()
	end
	local holder = ServerStorage:FindFirstChild(Tool.TEMPLATE)
	if holder then
		holder:Destroy()
	end
	return true
end

-- The avatar template: the Studio user's own avatar (the model itself stays Archivable, or AvatarKid's Clone fails).
function Tool.template()
	local holder = ServerStorage:FindFirstChild(Tool.TEMPLATE)
	if holder then
		local found = holder:FindFirstChildWhichIsA("Model")
		if found then
			return found
		end
	else
		holder = Instance.new("Folder")
		holder.Name = Tool.TEMPLATE
		holder.Archivable = false
		holder.Parent = ServerStorage
	end
	local userId = game:GetService("StudioService"):GetUserId()
	local model = Players:CreateHumanoidModelFromUserId(userId)
	model.Name = "Avatar"
	model.Parent = holder
	return model
end

local function part(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Archivable = false
	for k, v in props do
		p[k] = v
	end
	return p
end

-- A long floor strip under a run (feet = the start, running along its LookVector).
function Tool.stage(feet, length)
	local model = Instance.new("Model")
	model.Name = "Stage"
	model.Archivable = false
	part({ Name = "Floor", Size = Vector3.new(60, 1, length + 80), CFrame = feet * CFrame.new(0, -0.5, -length / 2), Color = Color3.fromRGB(232, 168, 58), Parent = model })
	for i = 0, math.floor(length / 8) do
		part({ Name = "Tick", Size = Vector3.new(60, 0.05, 0.3), CFrame = feet * CFrame.new(0, 0.02, -i * 8), Color = Color3.fromRGB(200, 120, 30), Parent = model })
	end
	part({ Name = "Wall", Size = Vector3.new(1, 12, length + 80), CFrame = feet * CFrame.new(-14, 6, -length / 2), Color = Color3.fromRGB(196, 188, 236), Parent = model })
	model.Parent = Tool.folder()
	return model
end

--[[
	A runner: a fake character + a real Puppet holding `weaponId` at `feet`. runner.step(dt, speed, opts) moves the root
	forward (along feet.LookVector, or opts.Direction in the body's space) at `speed` and poses the puppet.
	opts: Loader, Template, Color, Id, AimPitch, Fire (seconds between "Fire" actions; nil = none)
]]
function Tool.runner(loader, feet, weaponId, opts)
	opts = opts or {}
	local Puppet = loader:Require(StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.Puppet)
	local CharacterRig = loader:Require(ReplicatedStorage.Shared.Movement.CharacterRig)
	local CharacterState = loader:Require(ReplicatedStorage.Shared.Types.CharacterState)
	local ID = CharacterState.Id
	local character = Instance.new("Model")
	character.Name = "FakeCharacter"
	character.Archivable = false
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Shape = Enum.PartType.Ball
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.Transparency = 1
	root.Archivable = false
	root.Size = CharacterRig.GetColliderSize()
	local feetOffset = CharacterRig.GetFeetOffset()
	root.CFrame = feet * CFrame.new(0, feetOffset, 0)
	root.Parent = character
	local holder = opts.Parent or Tool.folder()
	character.Parent = holder

	local puppet = Puppet.new()
	puppet:Assign(opts.Id or 7101, ID.KidGround)
	puppet:SetTemplate(opts.Template or Tool.template())
	puppet:SetCharacter(character, root)
	puppet:SetInkColor(opts.Color or Color3.fromRGB(255, 140, 26))
	local pack = Workspace:FindFirstChild("InkBackpack") or ReplicatedStorage:FindFirstChild("InkBackpack")
	if pack and opts.Backpack ~= false then
		puppet:SetBackpack(pack, nil)
	end
	if weaponId then
		puppet:SetWeaponModel(weaponId, nil)
	end
	puppet.IsLocal = opts.IsLocal ~= false
	puppet.StateId = ID.KidGround
	puppet.Model.Archivable = false
	puppet.Model.Parent = holder
	puppet.Animator:Reset(ID.KidGround)
	local look = feet.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	puppet.AimYaw = yaw
	puppet.AimPitch = opts.AimPitch or math.rad(-5.7)

	local ctx = { CameraPosition = feet.Position + Vector3.new(0, 8, 9), QualityScale = 100, Parts = {}, CFrames = {}, Count = 0 }
	local runner = { Puppet = puppet, Root = root, Character = character, Ctx = ctx, Time = 0, Distance = 0 }
	local fireT = 0
	function runner.step(dt, speed, stepOpts)
		stepOpts = stepOpts or {}
		local dir = stepOpts.Direction or Vector3.new(0, 0, -1)
		local world = feet.Rotation:VectorToWorldSpace(dir.Unit)
		root.CFrame = CFrame.new(root.Position + world * speed * dt) * feet.Rotation
		runner.Distance += speed * dt
		runner.Time += dt
		if opts.Fire then
			fireT += dt
			if fireT >= opts.Fire then
				fireT -= opts.Fire
				puppet.Animator:PlayAction("Fire")
			end
		end
		ctx.CameraPosition = root.Position + Vector3.new(0, 8, 9)
		ctx.Count = 0
		table.clear(ctx.Parts)
		table.clear(ctx.CFrames)
		puppet:Step(dt, ctx)
		if stepOpts.Move ~= false then
			Workspace:BulkMoveTo(ctx.Parts, ctx.CFrames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
	function runner.run(seconds, speed, stepOpts)
		local n = math.floor(seconds / Tool.DT + 0.5)
		for i = 1, n do
			runner.step(Tool.DT, speed, { Direction = stepOpts and stepOpts.Direction, Move = i == n })
		end
	end
	function runner.destroy()
		puppet:Destroy()
		character:Destroy()
	end
	return runner
end

-- The match camera (CameraConfig, FollowRig defaults): boom 18, pivot 7.4 above the feet, lens lift 0.6, pitch -5.7
-- deg; returns the lens position and a look-at point for screen_capture.
function Tool.matchCamera(feetCFrame, boom, pitchDeg, side)
	boom = boom or 18
	local pitch = math.rad(pitchDeg or -5.7)
	local look = feetCFrame.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	local forward = Vector3.new(-math.sin(yaw) * math.cos(pitch), math.sin(pitch), -math.cos(yaw) * math.cos(pitch))
	local right = Vector3.new(math.cos(yaw), 0, -math.sin(yaw))
	local pivot = feetCFrame.Position + Vector3.new(0, 7.4, 0)
	local lens = pivot - forward * boom + Vector3.new(0, 0.6, 0) + right * (side or 0)
	return lens, lens + forward * 30
end

-- ===== first-person gun previews =====
Tool.EYE_HEIGHT = 3.45
Tool.FP_FOV = 88.5 -- vertical degrees of the 120 deg horizontal first-person view at 16:9

-- A first-person stage at `eye` (floor at eye height below, a wall ahead, a ramp like the reference's).
function Tool.fpStage(eye)
	local feet = CFrame.new(eye.Position - Vector3.new(0, Tool.EYE_HEIGHT, 0)) * eye.Rotation
	local model = Instance.new("Model")
	model.Name = "FpStage"
	model.Archivable = false
	part({ Name = "Floor", Size = Vector3.new(120, 1, 120), CFrame = feet * CFrame.new(0, -0.5, -40), Color = Color3.fromRGB(240, 164, 50), Parent = model })
	part({ Name = "Wall", Size = Vector3.new(120, 30, 1), CFrame = feet * CFrame.new(0, 15, -70), Color = Color3.fromRGB(196, 188, 236), Parent = model })
	part({ Name = "Block", Size = Vector3.new(10, 6, 10), CFrame = feet * CFrame.new(16, 3, -30), Color = Color3.fromRGB(60, 90, 220), Parent = model })
	part({ Name = "Block2", Size = Vector3.new(8, 4, 8), CFrame = feet * CFrame.new(-18, 2, -26), Color = Color3.fromRGB(240, 140, 40), Parent = model })
	model.Parent = Tool.folder()
	return model
end

-- A bare copy of the held gun (WeaponModels.<id>): returns the model, its parts, their grip offsets and its box centre.
function Tool.gunCopy(weaponId)
	local template = ReplicatedStorage.WeaponModels:FindFirstChild(weaponId)
	local model = template:Clone()
	model.Archivable = false
	local grip = model.PrimaryPart
	local g = grip.CFrame
	local parts, offsets = {}, {}
	local minV, maxV = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = true
			item.CanCollide = false
			item.CanQuery = false
			item.CanTouch = false
			item.Archivable = false
			table.insert(parts, item)
			local o = g:ToObjectSpace(item.CFrame)
			table.insert(offsets, o)
			if item.Transparency < 1 then
				local half = item.Size / 2
				for x = -1, 1, 2 do
					for y = -1, 1, 2 do
						for z = -1, 1, 2 do
							local pt = o:PointToWorldSpace(half * Vector3.new(x, y, z))
							minV = minV:Min(pt)
							maxV = maxV:Max(pt)
						end
					end
				end
			end
		end
	end
	model.Parent = Tool.folder()
	return { Model = model, Parts = parts, Offsets = offsets, Center = (minV + maxV) / 2 }
end

function Tool.placeGun(gun, grip)
	local cframes = {}
	for i, o in gun.Offsets do
		cframes[i] = grip * o
	end
	Workspace:BulkMoveTo(gun.Parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

--[[
	Builds first-person slots: for each entry { View = CFrame?, T = number?, Input = {...}? } an eye 300 studs apart along
	+X from `origin`, a stage and the gun placed by the (draft) ViewGun with that inspect View (or InspectMotion's sample
	at T). Returns the capture list { Eye position, LookAt }. opts: Loader, Weapon, Frames (ViewGun steps to settle).
]]
function Tool.fpSlots(entries, opts)
	opts = opts or {}
	local loader = opts.Loader or Tool.loader({})
	local ViewGun = loader:Require(StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.ViewGun)
	local InspectMotion = loader:Require(ReplicatedStorage.Shared.Characters.InspectMotion)
	local origin = opts.Origin or Vector3.new(4000, 900, 4000)
	local captures = {}
	for index, entry in entries do
		local eye = CFrame.new(origin + Vector3.new((index - 1) * 300, 0, 0)) * CFrame.fromOrientation(math.rad(entry.Pitch or -4), 0, 0)
		Tool.fpStage(CFrame.new(eye.Position))
		local gun = Tool.gunCopy(entry.Weapon or opts.Weapon or "InkAK")
		local view = entry.View
		if view == nil and entry.T ~= nil then
			view = InspectMotion.sample(entry.T).View
		end
		local state = ViewGun.new()
		local grip
		local frames = entry.Frames or opts.Frames or 1
		for f = 1, frames do
			local input = {
				Camera = eye,
				Speed = 0,
				Grounded = true,
				Zoomed = false,
				Reloading = false,
				Length = 2,
				Center = gun.Center,
				Inspect = if view ~= nil and view ~= CFrame.identity then view else nil,
			}
			for k, v in entry.Input or {} do
				input[k] = if type(v) == "function" then v(f) else v
			end
			grip = ViewGun.step(state, 1 / 60, input)
		end
		Tool.placeGun(gun, grip)
		local look = eye.Position + eye.LookVector * 20
		table.insert(captures, string.format("[%d] eye {%.2f,%.2f,%.2f} at {%.2f,%.2f,%.2f}", index, eye.X, eye.Y, eye.Z, look.X, look.Y, look.Z))
	end
	return table.concat(captures, "\n")
end

return Tool
