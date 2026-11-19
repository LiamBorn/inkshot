-- fps_polish: Edit-mode preview of the first-person rig (no playtest). Paste into execute_luau (Edit), Studio in
-- front so it draws; then call screen_capture. State lives in _G.FppPreview between calls.
--   POSE = "Setup" builds it (camera at 80 degrees, the real rig, the held gun's model) ... "Clear" removes everything.
--   Others step the real FpsViewModel to a moment and leave it standing for the capture.
--   After this paste, later calls are one line:  return _G.FppPreviewRun("Carry", "InkAK")
--   POSE: Setup | Hip | Carry | CarryB | Trigger | Kick | QuickDraw | Clear;  GUN: InkAK | InkBurstRifle | InkShotgun |
--   InkSniper | InkRPG | InkPistol
_G.FppPreviewRun = function(POSE: string, GUN: string): string
local P = _G.FppPreview
if POSE == "Clear" then
	if P ~= nil then
		pcall(function() P.View:Destroy() end)
		P.Folder:Destroy()
		workspace.CurrentCamera.FieldOfView = P.Fov
		workspace.CurrentCamera.CFrame = P.CameraWas
		_G.FppPreview = nil
	end
	return "cleared"
end
local RS = game:GetService("ReplicatedStorage")
local C = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
if P == nil then
	local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
	local loader = F.new()
	local folder = Instance.new("Folder")
	folder.Name = "FppPreview"
	folder.Archivable = false
	folder.Parent = workspace
	P = {
		Folder = folder,
		Loader = loader,
		Fps = loader:Require(C.CharacterVisualController.FpsViewModel),
		Recoil = loader:Require(RS.Shared.Weapons.Recoil),
		Fov = workspace.CurrentCamera.FieldOfView,
		CameraWas = workspace.CurrentCamera.CFrame,
		Trigger = false,
		Phase = 0,
	}
	P.View = P.Fps.new({ Parent = function() return folder end, IsTriggerDown = function() return P.Trigger end })
	_G.FppPreview = P
end
local cam = workspace.CurrentCamera
cam.FieldOfView = 80
-- a level view from where the editor camera stands
local look = cam.CFrame.LookVector
local flat = Vector3.new(look.X, 0, look.Z)
flat = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
local view = CFrame.lookAt(cam.CFrame.Position, cam.CFrame.Position + flat)
cam.CFrame = view
-- the held gun's model, moved by its Grip
if P.GunId ~= GUN then
	if P.Gun then P.Gun:Destroy() end
	local template = RS.WeaponModels:FindFirstChild(GUN)
	P.Gun = template:Clone()
	P.Gun.Archivable = false
	for _, d in P.Gun:GetDescendants() do
		if d:IsA("BasePart") then d.Anchored = true d.CanCollide = false end
	end
	P.Gun.Parent = P.Folder
	P.GunId = GUN
	P.View:Hide()
end
local gripPart = P.Gun.PrimaryPart or P.Gun:FindFirstChild("Grip")
-- the arms as each rig's Idle animation holds them (animations do not run in Edit mode): the Idle keyframes' poses
local IDLE = {
	AutoBlaster = {
		RightArmJoint = { Vector3.new(-0.5, 0.017, -0.098), Vector3.new(9.8, 10.2, 1.8) },
		LeftArmJoint = { Vector3.new(0.346, 0.307, 0.325), Vector3.new(17.2, -31.6, -10.3) },
	},
	Blaster = {
		RightArmJoint = { Vector3.new(-0.48, -0.003, -0.132), Vector3.new(6.7, 11.2, 0) },
		LeftArmJoint = { Vector3.new(0.46, -0.178, -0.077), Vector3.new(16.4, -34.6, 0) },
	},
}
local function idlePose()
	for _, rig in P.Folder:GetChildren() do
		if rig:IsA("Model") and string.sub(rig.Name, 1, 13) == "FpsViewModel_" then
			for jointName, pose in IDLE[string.sub(rig.Name, 14)] or {} do
				local joint = rig:FindFirstChild(jointName, true)
				if joint ~= nil and joint:IsA("Motor6D") then
					joint.Transform = CFrame.new(pose[1]) * CFrame.fromOrientation(math.rad(pose[2].X), math.rad(pose[2].Y), math.rad(pose[2].Z))
				end
			end
		end
	end
end
local function step(velocity, extra)
	local speed = Vector2.new(velocity.X, velocity.Z).Magnitude
	P.Phase = (P.Phase + speed / 60 * 0.125 * math.pi) % (2 * math.pi)
	local input = {
		Camera = view, Dt = 1 / 60, WeaponId = GUN, Velocity = view:VectorToWorldSpace(velocity), Zoomed = false, Clearance = nil,
		Length = 2, MuzzleOffset = Vector3.new(0, 0.5, -2), Inspect = nil, Center = Vector3.new(0, 0.3, -0.7),
		Support = Vector3.new(-0.2, 0.25, -1.1), FieldOfView = 80, ReloadEndsAt = nil, Now = 100, Grounded = true, Aiming = 0,
		Stride = P.Phase, StrideK = math.clamp(speed / 24, 0, 1), TopSpeed = 26.4, Motion = 1,
		SkinColor = Color3.fromRGB(216, 164, 122), InkColor = Color3.fromRGB(40, 220, 230),
	}
	for k, v in extra or {} do input[k] = v end
	idlePose()
	local grip = P.View:Step(input)
	if grip ~= nil then
		P.Gun:PivotTo(grip * gripPart.CFrame:ToObjectSpace(P.Gun:GetPivot()))
	end
	return grip
end
local RUN = Vector3.new(0, 0, -26.4)
P.Trigger = false
step(Vector3.zero) -- the rig exists from here on (its Idle pose is set before every step)
local note = POSE .. " " .. GUN
if POSE == "Setup" or POSE == "Hip" then
	for _ = 1, 40 do step(Vector3.zero) end
elseif POSE == "Carry" or POSE == "CarryB" then
	for _ = 1, 40 do step(Vector3.zero) end
	for _ = 1, (if POSE == "Carry" then 120 else 138) do step(RUN) end
elseif POSE == "Trigger" then
	for _ = 1, 120 do step(RUN) end
	P.Trigger = true
	step(RUN)
elseif POSE == "Kick" then
	for _ = 1, 40 do step(Vector3.zero) end
	P.View:OnShot(P.Recoil.shot(P.Recoil.get(GUN), { Seed = 7, Charge = 1 }))
	step(Vector3.zero)
	step(Vector3.zero)
	step(Vector3.zero)
elseif POSE == "QuickDraw" then
	for _ = 1, 40 do step(Vector3.zero) end
	P.View:Hide()
	P.View:MarkQuickDraw(GUN)
	step(Vector3.zero)
	step(Vector3.zero)
	step(Vector3.zero)
end
local f = P.View:Inspect().Feel
return string.format("%s: Run %.2f Kick %.3f Rise %.1f Draw %.2f", note, f.Run, f.Kick, f.Rise, f.Draw)
end
return _G.FppPreviewRun("Setup", "InkAK")
