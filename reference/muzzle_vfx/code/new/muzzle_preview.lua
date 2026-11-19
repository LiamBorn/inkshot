-- Edit-mode preview of the gun muzzle shot (run with execute_luau, Edit). The real gun models (ReplicatedStorage
-- .WeaponModels) at y = 700, each firing through the NEW ShotVfx (staged copies from server.py, nothing live changes):
-- the AK and pistol (1 round), the shotgun (8 pellets), the sniper and RPG (big). Each shot's "gameplay muzzle" origin
-- sits 1 stud right and 1 up of the visible tip, like a real shot, so the streak bends from the tip to the shot's path.
-- Workspace.MuzzlePreview attributes: HoldAt = seconds after the next volley (all guns fire together; it freezes there
-- and sets Held), Stop = true. Layout and timing only (Edit drops frames; colour: judge in a playtest).
local PORT = 8861
local INK = Color3.fromHex("#ff8a14")
local Y = 700

local Http = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local RunService = game:GetService("RunService")

local old = workspace:FindFirstChild("MuzzlePreview")
if old then
	old:SetAttribute("Stop", true)
	task.wait(0.3)
	old:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = "MuzzlePreview"
folder.Archivable = false
folder.Parent = workspace
local staged = Instance.new("Folder")
staged.Name = "Staged"
staged.Parent = folder

local function stage(file, name, patches)
	local source = Http:GetAsync(("http://127.0.0.1:%d/%s.lua"):format(PORT, file), true)
	for _, pair in patches do
		local at = string.find(source, pair[1], 1, true)
		assert(at ~= nil, file .. ": staging anchor missing: " .. pair[1])
		source = string.sub(source, 1, at - 1) .. pair[2] .. string.sub(source, at + #pair[1])
	end
	local module = Instance.new("ModuleScript")
	module.Name = name
	module.Parent = staged
	SES:UpdateSourceAsync(module, function()
		return source
	end)
	return module
end
stage("ShotVfxConfig", "ShotVfxConfig", {
	{ "require(script.Parent.Parent.Core.Immutable)", "require(game:GetService(\"ReplicatedStorage\").Shared.Core.Immutable)" },
})
local vfxModule = stage("ShotVfx", "ShotVfx", { { "require(ReplicatedStorage.Shared.Config.ShotVfxConfig)", "require(script.Parent.ShotVfxConfig)" } })
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local ShotVfx = F.new():Require(vfxModule)

-- a floor and the guns
local floor = Instance.new("Part")
floor.Anchored = true
floor.Size = Vector3.new(60, 1, 40)
floor.CFrame = CFrame.new(0, Y - 4.5, -6)
floor.Color = Color3.fromRGB(70, 74, 92)
floor.Parent = folder
local vfx = ShotVfx.new({
	Parent = folder,
	Camera = function()
		return workspace.CurrentCamera.CFrame.Position
	end,
	Tier = "High",
	Preload = false,
})
local GUNS = {
	{ Id = "InkPistol", X = -12, Rounds = 1, Big = false, Every = 0.18 },
	{ Id = "InkAK", X = -6, Rounds = 1, Big = false, Every = 0.1 },
	{ Id = "InkShotgun", X = 0, Rounds = 8, Big = false, Every = 0.5 },
	{ Id = "InkSniper", X = 6, Rounds = 1, Big = true, Every = 0.7 },
	{ Id = "InkRPG", X = 12, Rounds = 1, Big = true, Every = 0.9 },
}
for _, gun in GUNS do
	local template = game.ReplicatedStorage.WeaponModels:FindFirstChild(gun.Id)
	local model = template:Clone()
	model:PivotTo(CFrame.new(gun.X, Y, 0)) -- Grip at the palm, -Z = the barrel
	model.Parent = folder
	local grip = model:FindFirstChild("Grip")
	gun.Muzzle = grip:FindFirstChild("Muzzle")
	gun.Next = 0
end

local parts, cframes = {}, {}
local clock = 0
local holdAt: number? = nil
local volleyAt = 0
task.spawn(function()
	local last = os.clock()
	while folder.Parent and not folder:GetAttribute("Stop") do
		RunService.Heartbeat:Wait()
		local now = os.clock()
		local dt = math.min(now - last, 0.1)
		last = now
		local hold = folder:GetAttribute("HoldAt")
		if type(hold) == "number" and holdAt == nil then
			holdAt = hold
			-- next volley: every gun fires together
			for _, gun in GUNS do
				gun.Next = clock
			end
			volleyAt = clock
			folder:SetAttribute("Held", false)
		end
		if holdAt ~= nil and clock - volleyAt >= holdAt then
			if not folder:GetAttribute("Held") then
				vfx:SetTimeScale(0)
				folder:SetAttribute("Held", true)
			end
			if folder:GetAttribute("HoldAt") == nil then
				holdAt = nil
				vfx:SetTimeScale(1)
				folder:SetAttribute("Held", false)
			end
			continue
		end
		clock += dt
		for _, gun in GUNS do
			if clock >= gun.Next then
				gun.Next = clock + gun.Every
				local tip = gun.Muzzle.WorldPosition
				local origin = tip + Vector3.new(1, 1, 0)
				vfx:MuzzleShot(gun.Muzzle, origin, Vector3.new(0, 0, -1), INK, gun.Rounds, gun.Big)
			end
		end
		table.clear(parts)
		table.clear(cframes)
		vfx:Step(dt, parts, cframes)
		if #parts > 0 then
			workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
	vfx:Destroy()
end)
return "preview running"
