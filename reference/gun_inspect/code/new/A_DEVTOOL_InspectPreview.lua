--!nocheck
--[[
	A_DEVTOOL_InspectPreview — DEV ONLY, never pushed into the place (gun inspect build, stream A, 2026-10-10).
	Edit-mode look check of the match gun inspect from the real match camera (CameraConfig / FollowRig): real Puppets
	(CharacterVisualController.Puppet, the user's avatar template, the ink backpack, each gun) posed through the real
	PuppetAnimator path (drafts injected over the bridge), the gun turned exactly like CharacterVisualController
	(applyGunPose about the gun's box centre, InspectMotion.withLift). Everything it makes is non-Archivable and lives in
	Workspace.A_InspectPreview (Tool.clear() removes it).
]]

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local Tool = {}
local BRIDGE = "http://127.0.0.1:8841/"
local baseEnv = getfenv(1)

Tool.FOLDER = "A_InspectPreview"
Tool.TEMPLATE_FOLDER = "A_InspectPreview_Template"
Tool.DT = 1 / 60
Tool.Guns = { "InkAK", "InkBurstRifle", "InkShotgun", "InkSniper", "InkRPG", "InkPistol" }
Tool.Times = { 0.3, 1.0, 1.55, 2.0, 2.7 }

-- the match camera (CameraConfig): kid boom 18 + the inspect's -9, pivot 7.4 above the feet, lens lift 0.6, the
-- over-the-shoulder slide below boom 11.2 (FollowRig), vertical FOV from the default 82 deg horizontal + the kick
Tool.Camera = {
	PivotHeight = 7.4,
	LensLift = 0.6,
	Boom = 9,
	ShoulderMax = 2.2,
	ShoulderStart = 11.2,
	ShoulderFull = 4,
	Pitch = math.rad(-5.729578),
	HorizontalFov = 82,
	FovKick = -3,
	KickToVertical = 0.8,
	Aspect = 1919 / 1080,
}

local function smoothstep(edge0, edge1, x)
	local t = math.clamp((x - edge0) / (edge1 - edge0), 0, 1)
	return t * t * (3 - 2 * t)
end

function Tool.verticalFov(cam)
	cam = cam or Tool.Camera
	local base = math.deg(2 * math.atan(math.tan(math.rad(cam.HorizontalFov) / 2) / (16 / 9)))
	return base + cam.FovKick * cam.KickToVertical
end

-- The lens CFrame for a character whose feet are at `feet` (facing its LookVector = the camera yaw).
function Tool.lens(feet, cam)
	cam = cam or Tool.Camera
	local look = feet.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	local pitch = cam.Pitch
	local forward = Vector3.new(-math.sin(yaw) * math.cos(pitch), math.sin(pitch), -math.cos(yaw) * math.cos(pitch))
	local right = Vector3.new(math.cos(yaw), 0, -math.sin(yaw))
	local pivot = feet.Position + Vector3.new(0, cam.PivotHeight, 0)
	local shoulder = cam.ShoulderMax * smoothstep(cam.ShoulderStart, cam.ShoulderFull, cam.Boom)
	local lens = pivot - forward * cam.Boom + Vector3.new(0, cam.LensLift, 0) + right * shoulder
	return CFrame.new(lens) * CFrame.fromOrientation(pitch, yaw, 0), yaw, pitch
end

-- A FreshRequire loader with draft sources (bridge files) injected in order: { { ModuleScript, "file.lua" }, ... }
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

-- The standard drafts of stream A (InspectMotion, KidPoser, PuppetAnimator), or the live sources when live = true.
function Tool.standardLoader(live)
	local chars = ReplicatedStorage.Shared.Characters
	if live then
		return Tool.loader({})
	end
	return Tool.loader({
		{ chars.InspectMotion, "A_ReplicatedStorage.Shared.Characters.InspectMotion.lua" },
		{ chars.KidPoser, "A_ReplicatedStorage.Shared.Characters.KidPoser.lua" },
		{ chars.PuppetAnimator, "A_ReplicatedStorage.Shared.Characters.PuppetAnimator.lua" },
	})
end

function Tool.template()
	local folder = ServerStorage:FindFirstChild(Tool.TEMPLATE_FOLDER)
	return if folder then folder:FindFirstChildWhichIsA("Model") else nil
end

function Tool.clear()
	local existing = Workspace:FindFirstChild(Tool.FOLDER)
	if existing then
		existing:Destroy()
	end
	return Workspace:FindFirstChild(Tool.FOLDER) == nil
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

-- A slot: a floor, a lavender back wall 30 studs ahead, a yellow ramp to the side (the reference's colours)
function Tool.stage(feet, name)
	local model = Instance.new("Model")
	model.Name = name
	model.Archivable = false
	part({ Name = "Floor", Size = Vector3.new(70, 1, 70), CFrame = feet * CFrame.new(0, -0.5, -20), Color = Color3.fromRGB(214, 210, 230), Parent = model })
	part({ Name = "Wall", Size = Vector3.new(70, 40, 1), CFrame = feet * CFrame.new(0, 20, -42), Color = Color3.fromRGB(196, 188, 236), Parent = model })
	part({ Name = "WallL", Size = Vector3.new(1, 40, 50), CFrame = feet * CFrame.new(-26, 20, -18), Color = Color3.fromRGB(206, 200, 240), Parent = model })
	local ramp = Instance.new("WedgePart")
	ramp.Anchored = true
	ramp.CanCollide = false
	ramp.CanQuery = false
	ramp.Archivable = false
	ramp.Material = Enum.Material.SmoothPlastic
	ramp.Size = Vector3.new(14, 8, 20)
	ramp.CFrame = feet * CFrame.new(14, 4, -26) * CFrame.Angles(0, math.pi, 0)
	ramp.Color = Color3.fromRGB(250, 200, 40)
	ramp.Parent = model
	model.Parent = Tool.folder()
	return model
end

-- The CharacterVisualController gun-pose code (refreshGunPose / applyGunPose), copied verbatim in behaviour
local CORNERS = {}
for x = -1, 1, 2 do
	for y = -1, 1, 2 do
		for z = -1, 1, 2 do
			table.insert(CORNERS, Vector3.new(x, y, z))
		end
	end
end

function Tool.gunPose(puppet)
	local id = puppet.WeaponModelId
	local found = if id ~= nil then puppet.Model:FindFirstChild(id) else nil
	local gun = if found ~= nil and found:IsA("Model") and found.PrimaryPart ~= nil then found else nil
	if gun == nil then
		return nil
	end
	local grip = gun.PrimaryPart
	local gripCFrame = grip.CFrame
	local minV = Vector3.new(math.huge, math.huge, math.huge)
	local maxV = -minV
	local parts = {}
	for _, item in gun:GetDescendants() do
		if item:IsA("BasePart") then
			parts[item] = true
			if item.Transparency < 1 then
				local half = item.Size / 2
				for _, corner in CORNERS do
					local point = gripCFrame:PointToObjectSpace(item.CFrame:PointToWorldSpace(half * corner))
					minV = minV:Min(point)
					maxV = maxV:Max(point)
				end
			end
		end
	end
	return { Model = gun, Grip = grip, Parts = parts, Center = CFrame.new((minV + maxV) / 2) }
end

function Tool.applyTurn(pose, offset, parts, cframes, first, last, pivotAt)
	local gripCFrame = nil
	for index = first, last do
		if parts[index] == pose.Grip then
			gripCFrame = cframes[index]
			break
		end
	end
	if gripCFrame == nil then
		return nil
	end
	local center = pose.Center
	if pivotAt ~= nil and pivotAt ~= 0 then
		center = CFrame.new(center.Position * (1 - pivotAt))
	end
	local pivot = gripCFrame * center
	local move = pivot * offset * pivot:Inverse()
	for index = first, last do
		if pose.Parts[parts[index]] then
			cframes[index] = move * cframes[index]
		end
	end
	return gripCFrame, move
end

-- Builds a posed character at `feet` holding `weaponId` at inspect time `t` (nil = the hold, no inspect).
-- opts: Loader, Template, Color, AimPitch (camera pitch), Seconds before the inspect (settle), Hold = custom pose fn
function Tool.character(loader, feet, weaponId, t, opts)
	opts = opts or {}
	local Puppet = loader:Require(StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.Puppet)
	local CharacterRig = loader:Require(ReplicatedStorage.Shared.Movement.CharacterRig)
	local CharacterState = loader:Require(ReplicatedStorage.Shared.Types.CharacterState)
	local InspectMotion = loader:Require(ReplicatedStorage.Shared.Characters.InspectMotion)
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
	root.CFrame = feet * CFrame.new(0, CharacterRig.GetFeetOffset(), 0)
	root.Parent = character
	local holder = opts.Parent or Tool.folder()
	character.Parent = holder

	local puppet = Puppet.new()
	puppet:Assign(opts.Id or 7001, ID.KidGround)
	puppet:SetTemplate(opts.Template or Tool.template())
	puppet:SetCharacter(character, root)
	puppet:SetInkColor(opts.Color or Color3.fromRGB(178, 240, 44))
	local pack = Workspace:FindFirstChild("InkBackpack")
	if pack and opts.Backpack ~= false then
		puppet:SetBackpack(pack, nil)
	end
	puppet:SetWeaponModel(weaponId, nil)
	puppet.IsLocal = true
	puppet.StateId = ID.KidGround
	puppet.Model.Name = "Puppet_" .. tostring(weaponId) .. "_" .. tostring(t)
	puppet.Model.Archivable = false
	puppet.Model.Parent = holder
	puppet.Animator:Reset(ID.KidGround)

	local look = feet.LookVector
	puppet.AimYaw = math.atan2(-look.X, -look.Z)
	puppet.AimPitch = opts.AimPitch or Tool.Camera.Pitch

	local ctx = { CameraPosition = feet.Position + Vector3.new(0, 8, 9), QualityScale = 1, Parts = {}, CFrames = {}, Count = 0 }
	local function step()
		ctx.Count = 0
		table.clear(ctx.Parts)
		table.clear(ctx.CFrames)
		puppet:Step(Tool.DT, ctx)
	end
	for _ = 1, math.floor((opts.Settle or 1) / Tool.DT) do
		step()
	end
	if t ~= nil then
		puppet.Animator:PlayAction("Inspect", { Elapsed = 0 })
		local frames = math.floor(t / Tool.DT + 0.5)
		for _ = 1, frames do
			step()
		end
		puppet.Animator:PlayAction("Inspect", { Elapsed = t }) -- within the seek tolerance: the exact pose at t
		step()
	else
		step()
	end
	local turn = puppet.Animator.Kid.InspectGun
	local gunPose = Tool.gunPose(puppet)
	local gripCFrame, move = nil, nil
	if gunPose ~= nil then
		local offset = InspectMotion.withLift(turn, puppet.WeaponModelId)
		if turn ~= CFrame.identity then
			gripCFrame, move = Tool.applyTurn(gunPose, offset, ctx.Parts, ctx.CFrames, 1, ctx.Count, InspectMotion.PivotAt)
		else
			for index = 1, ctx.Count do
				if ctx.Parts[index] == gunPose.Grip then
					gripCFrame = ctx.CFrames[index]
				end
			end
		end
	end
	Workspace:BulkMoveTo(ctx.Parts, ctx.CFrames, Enum.BulkMoveMode.FireCFrameChanged)
	return {
		Puppet = puppet,
		Root = root,
		Character = character,
		Ctx = ctx,
		GunPose = gunPose,
		Grip = gripCFrame, -- the hand's grip (before the turn)
		Move = move, -- the turn applied to the gun (world)
		Turn = turn,
		Feet = feet,
	}
end

-- Ray (origin, unit dir, length) vs an oriented box: entry distance or nil
local function rayBox(origin, dir, length, cf, size)
	local o = cf:PointToObjectSpace(origin)
	local d = cf:VectorToObjectSpace(dir)
	local half = size / 2
	local tmin, tmax = 0, length
	for _, axis in { "X", "Y", "Z" } do
		local oa, da, ha = o[axis], d[axis], half[axis]
		if math.abs(da) < 1e-9 then
			if oa < -ha or oa > ha then
				return nil
			end
		else
			local t1 = (-ha - oa) / da
			local t2 = (ha - oa) / da
			if t1 > t2 then
				t1, t2 = t2, t1
			end
			tmin = math.max(tmin, t1)
			tmax = math.min(tmax, t2)
			if tmin > tmax then
				return nil
			end
		end
	end
	return tmin
end

local function inside(point, cf, size, shrink)
	local p = cf:PointToObjectSpace(point)
	local half = size / 2 - Vector3.one * (shrink or 0)
	return math.abs(p.X) <= half.X and math.abs(p.Y) <= half.Y and math.abs(p.Z) <= half.Z
end

-- How the posed gun reads from the match camera: screen box (fractions of the screen), visible share of the gun's
-- sample points (not behind the avatar or the backpack), which side faces the camera, clipping into the head / torso,
-- the handle's distance from the hand.
function Tool.measure(result, cam)
	cam = cam or Tool.Camera
	local lensCF = Tool.lens(result.Feet, cam)
	local vfov = math.rad(Tool.verticalFov(cam))
	local tanV = math.tan(vfov / 2)
	local tanH = tanV * cam.Aspect
	local ctx = result.Ctx
	local gunPose = result.GunPose
	if gunPose == nil then
		return nil
	end
	local blockers = {}
	local headCF, headSize, torsoCF, torsoSize = nil, nil, nil, nil
	local gunCFs = {}
	for index = 1, ctx.Count do
		local p = ctx.Parts[index]
		local cf = ctx.CFrames[index]
		if gunPose.Parts[p] then
			if p.Transparency < 1 then
				table.insert(gunCFs, { cf, p.Size })
			end
		elseif p.Transparency < 1 and p.LocalTransparencyModifier < 1 then
			table.insert(blockers, { cf, p.Size, p.Name })
			if p.Name == "Head" then
				headCF, headSize = cf, p.Size
			elseif p.Name == "UpperTorso" then
				torsoCF, torsoSize = cf, p.Size
			end
		end
	end
	-- sample points: a 5 x 3 x 3 grid inside each gun part box (the mesh fills most of it)
	local samples = {}
	for _, item in gunCFs do
		local cf, size = item[1], item[2]
		for i = 0, 4 do
			for j = 0, 2 do
				for k = 0, 2 do
					local local_ = Vector3.new((i / 4 - 0.5) * 0.8, (j / 2 - 0.5) * 0.6, (k / 2 - 0.5) * 0.6) * size
					table.insert(samples, cf:PointToWorldSpace(local_))
				end
			end
		end
	end
	local lensPos = lensCF.Position
	local visible, total, onScreen, bodyVisible = 0, 0, 0, 0
	local minX, maxX, minY, maxY = math.huge, -math.huge, math.huge, -math.huge
	local clipHead, clipTorso = 0, 0
	local HOLDING = { RightHand = true, RightLowerArm = true, RightUpperArm = true }
	for _, point in samples do
		total += 1
		local offset = point - lensPos
		local dist = offset.Magnitude
		local dir = offset / dist
		local blocked, bodyBlocked = false, false
		for _, b in blockers do
			local hit = rayBox(lensPos, dir, dist - 0.05, b[1], b[2])
			if hit ~= nil then
				blocked = true
				if not HOLDING[b[3]] then
					bodyBlocked = true
					break
				end
			end
		end
		if not blocked then
			visible += 1
		end
		if not bodyBlocked then
			bodyVisible += 1
		end
		local c = lensCF:PointToObjectSpace(point)
		if c.Z < 0 then
			local x = c.X / (-c.Z * tanH)
			local y = c.Y / (-c.Z * tanV)
			minX, maxX = math.min(minX, x), math.max(maxX, x)
			minY, maxY = math.min(minY, y), math.max(maxY, y)
			if math.abs(x) <= 1 and math.abs(y) <= 1 then
				onScreen += 1
			end
		end
		if headCF and inside(point, headCF, headSize, 0.05) then
			clipHead += 1
		end
		if torsoCF and inside(point, torsoCF, torsoSize, 0.05) then
			clipTorso += 1
		end
	end
	-- the gun's own frame after the turn: grip * GunYaw, turned
	local InspectYaw = CFrame.Angles(0, math.rad(16), 0)
	local gunCF = if result.Move then result.Move * result.Grip * InspectYaw else (result.Grip and result.Grip * InspectYaw)
	local facing, barrelScreen, topDot = 0, 0, 0
	local handGap = 0
	if gunCF then
		local toCamera = (lensPos - gunCF.Position).Unit
		facing = gunCF.RightVector:Dot(toCamera) -- +1: the right side faces the camera, -1: the left side
		topDot = gunCF.UpVector:Dot(toCamera)
		local barrel = lensCF:VectorToObjectSpace(gunCF.LookVector)
		barrelScreen = math.deg(math.atan2(barrel.Y, barrel.X)) -- 0 = pointing right on screen, 90 = up, 180 = left
		-- the grip point (the hand) vs where the turned gun's grip went
		if result.Move then
			handGap = (result.Move * result.Grip).Position - result.Grip.Position
			handGap = handGap.Magnitude
		end
	end
	local centre = gunCF and lensCF:PointToObjectSpace(result.Move and (result.Move * result.Grip * gunPose.Center).Position or (result.Grip * gunPose.Center).Position)
	return {
		Visible = if total > 0 then visible / total else 0,
		BodyVisible = if total > 0 then bodyVisible / total else 0,
		OnScreen = if total > 0 then onScreen / total else 0,
		ScreenX = { minX, maxX },
		ScreenY = { minY, maxY },
		Width = (maxX - minX) / 2, -- fraction of the screen width
		Height = (maxY - minY) / 2,
		Facing = facing,
		Top = topDot,
		Barrel = barrelScreen,
		ClipHead = clipHead / math.max(total, 1),
		ClipTorso = clipTorso / math.max(total, 1),
		HandGap = handGap,
		CentreScreen = centre and Vector2.new(centre.X / (-centre.Z * tanH), centre.Y / (-centre.Z * tanV)) or nil,
	}
end

function Tool.format(name, m)
	if m == nil then
		return name .. ": no gun"
	end
	return string.format(
		"%s: vis %3.0f%% (body %3.0f%%) scr %3.0f%% box x[%+.2f,%+.2f] y[%+.2f,%+.2f] size %.2fx%.2f side %+.2f top %+.2f barrel %4.0f clipHead %2.0f%% clipTorso %2.0f%% handGap %.2f",
		name,
		m.Visible * 100,
		m.BodyVisible * 100,
		m.OnScreen * 100,
		m.ScreenX[1],
		m.ScreenX[2],
		m.ScreenY[1],
		m.ScreenY[2],
		m.Width,
		m.Height,
		m.Facing,
		m.Top,
		m.Barrel,
		m.ClipHead * 100,
		m.ClipTorso * 100,
		m.HandGap
	)
end

-- A loader whose InspectMotion holds one fixed pose (the arm at pitch / yaw, weight 1, no gun turn): the solver's.
function Tool.fixedLoader(pitch, yaw)
	local chars = ReplicatedStorage.Shared.Characters
	local loader = Tool.loader({})
	local REST = { Weight = 0, AimPitch = 0, AimYaw = 0, Gun = CFrame.identity }
	local fake = {
		Duration = 3,
		Keys = {},
		rest = function()
			return { Weight = 0, AimPitch = 0, AimYaw = 0, Gun = CFrame.identity }
		end,
		sample = function()
			return { Weight = 1, AimPitch = pitch, AimYaw = yaw, Gun = CFrame.identity }
		end,
		blend = function(a, b, w)
			return b
		end,
		lift = function()
			return 1
		end,
		withLift = function(gun)
			return gun
		end,
	}
	local _ = REST
	loader._cache[chars.InspectMotion] = { value = fake }
	for _, item in {
		{ chars.KidPoser, "A_ReplicatedStorage.Shared.Characters.KidPoser.lua" },
		{ chars.PuppetAnimator, "A_ReplicatedStorage.Shared.Characters.PuppetAnimator.lua" },
	} do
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

--[[
	The gun angles (degrees about the gun's own axes, InspectMotion's key format) that turn the held gun, about the
	pivot (PivotAt 0 = its box centre, 1 = the grip), from the hand's hold into a wanted orientation: its barrel along
	`barrel` and its `side` (+1 right, -1 left) toward the match camera, `tilt` degrees rolled further (+ = top toward
	the camera). `barrel` is in the body's space (-Z forward, +X right, +Y up). The arm aims at (armPitch, armYaw).
	Returns the angles, the posed result (kept in the Workspace when opts.Keep) and its measures.
]]
function Tool.solve(gun, armPitch, armYaw, barrel, side, tilt, opts)
	opts = opts or {}
	local loader = Tool.fixedLoader(armPitch, armYaw)
	local feet = opts.Feet or CFrame.new(0, 700, 2400)
	local result = Tool.character(loader, feet, gun, 0.5, { Settle = 0.5, Parent = opts.Parent })
	local G = result.Grip
	local lensCF = Tool.lens(feet, opts.Camera)
	local body = feet.Rotation
	local b = body:VectorToWorldSpace(barrel).Unit
	local toCamera = (lensCF.Position - G.Position).Unit
	-- the gun frame: -Z along the barrel, X (right side) toward the camera (or away), rolled `tilt` about the barrel
	local x = toCamera - b * toCamera:Dot(b)
	x = x.Unit * side
	local z = -b
	local y = z:Cross(x)
	local D = CFrame.fromMatrix(Vector3.zero, x, y, z) * CFrame.Angles(0, 0, -math.rad(tilt or 0) * side)
	local yaw16 = CFrame.Angles(0, math.rad(16), 0)
	local R = yaw16:Inverse() * G.Rotation:Inverse() * D
	local rx, ry, rz = R:ToOrientation()
	-- apply it like the motion would (about the pivot) and measure
	local offset = CFrame.new(opts.Lift or Vector3.zero) * yaw16 * CFrame.fromOrientation(rx, ry, rz) * yaw16:Inverse()
	local pivotAt = opts.PivotAt or 0
	local pose = result.GunPose
	local centre = pose.Center
	local pivotLocal = CFrame.new(centre.Position * (1 - pivotAt))
	-- re-place the gun parts from the hand's hold, then turn them about the pivot
	local ctx = result.Ctx
	local pivot = G * pivotLocal
	local move = pivot * offset * pivot:Inverse()
	for index = 1, ctx.Count do
		if pose.Parts[ctx.Parts[index]] then
			ctx.CFrames[index] = move * ctx.CFrames[index]
		end
	end
	Workspace:BulkMoveTo(ctx.Parts, ctx.CFrames, Enum.BulkMoveMode.FireCFrameChanged)
	result.Move = move
	local m = Tool.measure(result, opts.Camera)
	if not opts.Keep then
		result.Puppet:Destroy()
		result.Character:Destroy()
	end
	return { math.deg(rx), math.deg(ry), math.deg(rz) }, result, m
end

local TAU = 2 * math.pi
local function nearest(target, value)
	return value + TAU * math.floor((target - value) / TAU + 0.5)
end

--[[
	Solves InspectMotion keys from intents. specs: { { T, Weight, ArmPitch, ArmYaw, Az, El, Side, Tilt, Roll, Lift }, ... }
	(Az / El: the barrel's direction left of forward / above the horizon, degrees; Side +1 right / -1 left toward the
	camera; Tilt degrees of the top toward the camera; Roll: the roll (degrees) this key should be near, picking the
	Euler branch so the keys interpolate the intended way). A spec with Fixed = { p, y, r } skips the solve.
	Returns Lua source lines in InspectMotion's key() format.
]]
function Tool.solveKeys(specs, gun, pivotAt)
	local lines = {}
	local prev = { 0, 0, 0 }
	for _, s in specs do
		local p, y, r
		if s.Fixed then
			p, y, r = s.Fixed[1], s.Fixed[2], s.Fixed[3]
		else
			local az, el = math.rad(s.Az), math.rad(s.El)
			local barrel = Vector3.new(-math.sin(az) * math.cos(el), math.sin(el), -math.cos(az) * math.cos(el))
			local angles = Tool.solve(gun, s.ArmPitch, s.ArmYaw, barrel, s.Side, s.Tilt, { PivotAt = pivotAt })
			local rx, ry, rz = math.rad(angles[1]), math.rad(angles[2]), math.rad(angles[3])
			local want = { math.rad(prev[1]), math.rad(prev[2]), math.rad(s.Roll) }
			local best, bestCost = nil, math.huge
			for _, c in { { rx, ry, rz }, { math.pi - rx, ry + math.pi, rz + math.pi } } do
				local a = { nearest(want[1], c[1]), nearest(want[2], c[2]), nearest(want[3], c[3]) }
				local cost = math.abs(a[1] - want[1]) + math.abs(a[2] - want[2]) + 2 * math.abs(a[3] - want[3])
				if cost < bestCost then
					best, bestCost = a, cost
				end
			end
			p, y, r = math.deg(best[1]), math.deg(best[2]), math.deg(best[3])
		end
		prev = { p, y, r }
		local lift = s.Lift or Vector3.zero
		table.insert(lines, string.format(
			"key(%s, %.2f, %.2f, %.2f, %.0f, %.0f, %.0f%s),",
			s.TName or string.format("%.2f", s.T), s.Weight, s.ArmPitch, s.ArmYaw, p, y, r,
			if lift.Magnitude > 0 then string.format(", Vector3.new(%.2f, %.2f, %.2f)", lift.X, lift.Y, lift.Z) else ""
		))
	end
	Tool.clear()
	return lines
end

-- Builds and measures every gun at every time; keep = leave the posed characters in the Workspace (slots along +X
-- from origin, spacing 120 studs) for captures. Returns the report and the capture list.
function Tool.run(opts)
	opts = opts or {}
	Tool.clear()
	local loader = opts.Loader or Tool.standardLoader(opts.Live)
	local origin = opts.Origin or Vector3.new(0, 700, 2400)
	local guns = opts.Guns or Tool.Guns
	local times = opts.Times or Tool.Times
	local lines = {}
	local captures = {}
	local slot = 0
	for _, gun in guns do
		for _, t in times do
			slot += 1
			local feet = CFrame.new(origin + Vector3.new((slot - 1) * 120, 0, 0))
			if opts.Keep then
				Tool.stage(feet, string.format("Slot_%s_%.2f", gun, t))
			end
			local result = Tool.character(loader, feet, gun, t, opts)
			local m = Tool.measure(result, opts.Camera)
			table.insert(lines, Tool.format(string.format("%-13s t=%.2f", gun, t), m))
			local lensCF = Tool.lens(feet, opts.Camera)
			table.insert(captures, {
				Gun = gun,
				T = t,
				Lens = { lensCF.X, lensCF.Y, lensCF.Z },
				Look = { (lensCF.Position + lensCF.LookVector * 20).X, (lensCF.Position + lensCF.LookVector * 20).Y, (lensCF.Position + lensCF.LookVector * 20).Z },
			})
			if not opts.Keep then
				result.Puppet:Destroy()
				result.Character:Destroy()
			end
		end
	end
	if not opts.Keep then
		Tool.clear()
	end
	return table.concat(lines, "\n"), captures
end

return Tool
