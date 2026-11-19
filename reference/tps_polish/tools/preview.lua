--!nocheck
--[[
	TPS_PREVIEW: DEV ONLY, never part of the place (third-person polish, 2026-11-12).
	Edit-mode look checks of the body: real Puppets posed through the live PuppetAnimator / KidPoser / Gait / Puppet
	path (compiled fresh from the live sources), frozen side by side at the phases of a run, a strafe, a backpedal, the
	firing stance, each gun's kick and the squid, for screen_capture. Everything it makes is non-Archivable and lives in
	Workspace.TpsPolishPreview and ServerStorage.TpsPolishTemplate (T.clear() removes both). After
	reference/walk_anim/code/new/WA_DEVTOOL.lua.
	Kept in Studio as ServerStorage.DevTools.TpsPreview (a non-Archivable StringValue), loaded with loadstring.
]]
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local SP = game:GetService("StarterPlayer")
local WS = game:GetService("Workspace")

local T = {}
T.FOLDER, T.TEMPLATE, T.DT = "TpsPolishPreview", "TpsPolishTemplate", 1 / 60
T.ORIGIN = Vector3.new(6000, 500, 6000)
local Controllers = SP.StarterPlayerScripts.Client.Controllers

function T.loader()
	return loadstring(SS.DevTools.FreshRequire.Source)().new()
end

function T.folder()
	local folder = WS:FindFirstChild(T.FOLDER)
	if folder == nil then
		folder = Instance.new("Folder")
		folder.Name = T.FOLDER
		folder.Archivable = false
		folder.Parent = WS
	end
	return folder
end

function T.clear(keepTemplate)
	local existing = WS:FindFirstChild(T.FOLDER)
	if existing then
		existing:Destroy()
	end
	local holder = SS:FindFirstChild(T.TEMPLATE)
	if holder and not keepTemplate then
		holder:Destroy()
	end
	return true
end

local RX = CFrame.fromMatrix(Vector3.zero, Vector3.new(0, 0, -1), Vector3.yAxis, Vector3.new(1, 0, 0))
local LX = RX:Inverse()
local TX = CFrame.fromMatrix(Vector3.zero, Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.yAxis)
-- A plain R6 avatar (the standard part sizes and Motor6Ds), coloured so the limbs read apart.
local function plainR6()
	local model = Instance.new("Model")
	local function part(name, size, center, color)
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame, p.Color = name, size, CFrame.new(center), color
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Parent = model
		return p
	end
	local skin, shirt, pants = Color3.fromRGB(240, 200, 160), Color3.fromRGB(70, 110, 200), Color3.fromRGB(50, 50, 70)
	local root = part("HumanoidRootPart", Vector3.new(2, 2, 1), Vector3.new(0, 3, 0), shirt)
	root.Transparency = 1
	local torso = part("Torso", Vector3.new(2, 2, 1), Vector3.new(0, 3, 0), shirt)
	local head = part("Head", Vector3.new(2, 1, 1), Vector3.new(0, 4.5, 0), skin)
	local armL = part("Left Arm", Vector3.new(1, 2, 1), Vector3.new(-1.5, 3, 0), skin)
	local armR = part("Right Arm", Vector3.new(1, 2, 1), Vector3.new(1.5, 3, 0), skin)
	local legL = part("Left Leg", Vector3.new(1, 2, 1), Vector3.new(-0.5, 1, 0), pants)
	local legR = part("Right Leg", Vector3.new(1, 2, 1), Vector3.new(0.5, 1, 0), Color3.fromRGB(90, 90, 120))
	local function joint(name, p0, p1, c0, c1)
		local m = Instance.new("Motor6D")
		m.Name = name
		m.Part0, m.Part1, m.C0, m.C1 = p0, p1, c0, c1
		m.Parent = p0
	end
	joint("RootJoint", root, torso, TX, TX)
	joint("Neck", torso, head, CFrame.new(0, 1, 0) * TX, CFrame.new(0, -0.5, 0) * TX)
	joint("Right Shoulder", torso, armR, CFrame.new(1, 0.5, 0) * RX, CFrame.new(-0.5, 0.5, 0) * RX)
	joint("Left Shoulder", torso, armL, CFrame.new(-1, 0.5, 0) * LX, CFrame.new(0.5, 0.5, 0) * LX)
	joint("Right Hip", torso, legR, CFrame.new(1, -1, 0) * RX, CFrame.new(0.5, 1, 0) * RX)
	joint("Left Hip", torso, legL, CFrame.new(-1, -1, 0) * LX, CFrame.new(-0.5, 1, 0) * LX)
	model.PrimaryPart = root
	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R6
	humanoid.Parent = model
	return model
end

-- The avatar template ("User" = the Studio user's own avatar as R6, like the game shows it; "Plain" = blocks). The
-- holder is non-Archivable; the model itself stays Archivable (AvatarKid clones it). Yields for "User".
function T.template(kind)
	kind = kind or "Plain"
	local holder = SS:FindFirstChild(T.TEMPLATE)
	if holder == nil then
		holder = Instance.new("Folder")
		holder.Name = T.TEMPLATE
		holder.Archivable = false
		holder.Parent = SS
	end
	local found = holder:FindFirstChild(kind)
	if found then
		return found
	end
	local model
	if kind == "User" then
		local id = game:GetService("StudioService"):GetUserId()
		local desc = Players:GetHumanoidDescriptionFromUserId(id)
		model = Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R6)
	else
		model = plainR6()
	end
	model.Name = kind
	model.Parent = holder
	return model
end

local function part(props)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Archivable = false
	for k, v in props do
		p[k] = v
	end
	return p
end

-- A floor (its top at `origin`), stud lines every 4 studs along Z and X, and two backdrop walls (behind -X and -Z).
function T.stage(origin, half)
	origin = origin or T.ORIGIN
	half = half or 70
	local model = Instance.new("Model")
	model.Name = "Stage"
	model.Archivable = false
	local floorColor, line = Color3.fromRGB(226, 226, 232), Color3.fromRGB(186, 186, 198)
	part({ Name = "Floor", Size = Vector3.new(half * 2, 1, half * 2), CFrame = CFrame.new(origin + Vector3.new(0, -0.5, 0)), Color = floorColor, Parent = model })
	for i = -half, half, 4 do
		part({ Name = "LineZ", Size = Vector3.new(half * 2, 0.04, 0.12), CFrame = CFrame.new(origin + Vector3.new(0, 0.01, i)), Color = line, Parent = model })
		part({ Name = "LineX", Size = Vector3.new(0.12, 0.04, half * 2), CFrame = CFrame.new(origin + Vector3.new(i, 0.01, 0)), Color = line, Parent = model })
	end
	part({ Name = "WallX", Size = Vector3.new(1, 40, half * 2), CFrame = CFrame.new(origin + Vector3.new(-half, 20, 0)), Color = Color3.fromRGB(150, 160, 190), Parent = model })
	part({ Name = "WallZ", Size = Vector3.new(half * 2, 40, 1), CFrame = CFrame.new(origin + Vector3.new(0, 20, -half)), Color = Color3.fromRGB(150, 160, 190), Parent = model })
	model.Parent = T.folder()
	return model
end

-- A patch of "ink" on the floor (a flat coloured slab), for the squid scenes.
function T.ink(center, size, color)
	return part({ Name = "Ink", Size = Vector3.new(size.X, 0.06, size.Z), CFrame = CFrame.new(center + Vector3.new(0, 0.03, 0)), Color = color or Color3.fromRGB(255, 140, 26), Material = Enum.Material.Glass, Parent = T.folder() })
end

--[[
	A runner: a fake character + a real Puppet. L = a FreshRequire loader (the live sources, compiled now).
	opts: Template, Color, Id, Weapon, IsLocal (default false: what other players see), Backpack
	r.place(pos, yaw, stateId)   teleport + reset the animator
	r.sim(frames, fn)            fn(frame, r) -> { V = world velocity, Turn = rad/s, State, Aim, Fire, AimOffset, Stop }
	r.flush(at)                  moves the parts (shifted so the feet stand at `at`, when given)
]]
function T.runner(L, opts)
	opts = opts or {}
	local Puppet = L:Require(Controllers.CharacterVisualController.Puppet)
	local CharacterRig = L:Require(RS.Shared.Movement.CharacterRig)
	local ID = L:Require(RS.Shared.Types.CharacterState).Id
	local character = Instance.new("Model")
	character.Name = "FakeCharacter"
	character.Archivable = false
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Shape = Enum.PartType.Ball
	root.Anchored, root.CanCollide, root.CanQuery, root.Transparency, root.Archivable = true, false, false, 1, false
	root.Size = CharacterRig.GetColliderSize()
	local feetOffset = CharacterRig.GetFeetOffset()
	root.Parent = character
	local holder = opts.Parent or T.folder()
	character.Parent = holder

	local puppet = Puppet.new()
	local id = opts.Id or 7101
	puppet:Assign(id, ID.KidGround)
	puppet:SetTemplate(opts.Template or T.template("Plain"))
	puppet:SetCharacter(character, root)
	puppet:SetInkColor(opts.Color or Color3.fromRGB(255, 140, 26))
	local pack = WS:FindFirstChild("InkBackpack") or RS:FindFirstChild("InkBackpack")
	if pack and opts.Backpack ~= false then
		puppet:SetBackpack(pack, nil)
	end
	puppet.IsLocal = opts.IsLocal == true
	puppet.Model.Archivable = false
	puppet.Model.Parent = holder

	local ctx = { CameraPosition = Vector3.zero, QualityScale = 100, Parts = {}, CFrames = {}, Count = 0 }
	local r = { Puppet = puppet, Root = root, Ctx = ctx, Pos = Vector3.zero, Yaw = 0, Frame = 0, ID = ID, Weapon = nil }
	function r.weapon(weaponId)
		if weaponId ~= r.Weapon then
			puppet:SetWeaponModel(weaponId, nil)
			r.Weapon = weaponId
		end
	end
	function r.place(pos, yaw, stateId)
		r.Pos, r.Yaw, r.Frame = pos, yaw or 0, 0
		root.CFrame = CFrame.new(pos + Vector3.new(0, feetOffset, 0)) * CFrame.Angles(0, r.Yaw, 0)
		puppet:Assign(id, stateId or ID.KidGround)
		puppet.StateId = stateId or ID.KidGround
		puppet.AimYaw, puppet.AimPitch = r.Yaw, math.rad(-5.7)
	end
	function r.sim(frames, fn)
		local anim = puppet.Animator
		for f = 1, frames do
			r.Frame += 1
			local c = if fn then fn(f, r) else nil
			if c then
				if c.Turn then
					r.Yaw += c.Turn * T.DT
				end
				if c.State then
					puppet.StateId = c.State
				end
				if c.Aim ~= nil then
					anim:PlayAction(if c.Aim then "AimStart" else "AimEnd")
				end
				if c.Fire then
					anim:PlayAction("Fire", c.FireData)
				end
				if c.V then
					r.Pos += c.V * T.DT
				end
			end
			root.CFrame = CFrame.new(r.Pos + Vector3.new(0, feetOffset, 0)) * CFrame.Angles(0, r.Yaw, 0)
			puppet.AimYaw = r.Yaw + (if c and c.AimOffset then c.AimOffset else 0)
			if c and c.AimPitch then
				puppet.AimPitch = c.AimPitch
			end
			ctx.CameraPosition = r.Pos + Vector3.new(0, 6, 12)
			ctx.Count = 0
			table.clear(ctx.Parts)
			table.clear(ctx.CFrames)
			puppet:Step(T.DT, ctx)
			if c and c.Stop then
				break
			end
		end
	end
	function r.flush(at)
		local delta = if at then at - r.Pos else Vector3.zero
		if delta.Magnitude > 0 then
			for i, cf in ctx.CFrames do
				ctx.CFrames[i] = cf + delta
			end
			root.CFrame += delta
			r.Pos += delta
		end
		WS:BulkMoveTo(ctx.Parts, ctx.CFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	-- the held gun's pitch as placed (degrees, + = muzzle up), from its first part
	function r.gunPitch()
		local p = puppet._gunParts and puppet._gunParts[1]
		if p == nil then
			return 0 / 0
		end
		for i, q in ctx.Parts do
			if q == p then
				local look = (ctx.CFrames[i] * puppet._gunOffsets[1]:Inverse()).LookVector
				return math.deg(math.asin(math.clamp(look.Y, -1, 1)))
			end
		end
		return 0 / 0
	end
	function r.destroy()
		puppet:Destroy()
		character:Destroy()
	end
	return r
end

-- N runners (made once, reused by every scene).
function T.cast(L, n, opts)
	local list = {}
	for i = 1, n do
		local o = table.clone(opts or {})
		o.Id = 7100 + i
		list[i] = T.runner(L, o)
	end
	return list
end

return T
