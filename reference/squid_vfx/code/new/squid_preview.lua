--!strict
-- Edit-mode preview of the squid-mode ink (run with execute_luau, Edit): a floor of ink at y = 700 and a wall, and every
-- CYCLE seconds: a squid dives in (FXConfig FormSplash), swims off leaving its wake (SwimWake, every 0.1 s like
-- MovementController), pops back to kid form (FormSplash x0.6); a second one dives into the wall (DiveSplash on the
-- wall's normal). The recipes' Ink lines are read from the REAL FXConfig and drawn through the REAL ShotVfx the way
-- FXController's playInk does (Chance, Offset, Globs' Land; High tier, CountScale 1).
-- Freeze: Workspace.SquidVfxPreview:SetAttribute("HoldAt", <cycle seconds>) ("Held" turns true); clear it to go on.
-- Stop: SetAttribute("Stop", true). Layout and timing only: Edit mode drops frames and its floor isn't real paint.
local RunService = game:GetService("RunService")
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local fresh = F.new()
local Client = game.StarterPlayer.StarterPlayerScripts.Client
local ShotVfx = fresh:Require(Client.Rendering.ProjectileRenderer.ShotVfx)
local FXConfig = fresh:Require(game.ReplicatedStorage.Shared.Config.FXConfig)

local old = workspace:FindFirstChild("SquidVfxPreview")
if old then
	old:SetAttribute("Stop", true)
	task.wait(0.2)
	old:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = "SquidVfxPreview"
folder.Archivable = false
folder.Parent = workspace

local Y = 700
local INK = Color3.fromHex("#a6f01a") -- the reference video's lime
local START = Vector3.new(0, Y + 0.5, 0)
local SWIM = Vector3.new(0, 0, 18) -- studs/s (slower than the game's, to see the wake)
local WALL_X = 14
local floor = Instance.new("Part")
floor.Name = "Floor"
floor.Anchored = true
floor.Size = Vector3.new(120, 1, 120)
floor.CFrame = CFrame.new(0, Y, 20)
floor.Color = INK
floor.Material = Enum.Material.SmoothPlastic
floor.Parent = folder
local wall = Instance.new("Part")
wall.Name = "Wall"
wall.Anchored = true
wall.Size = Vector3.new(1, 24, 40)
wall.CFrame = CFrame.new(WALL_X + 0.5, Y + 12, 10)
wall.Color = INK
wall.Material = Enum.Material.SmoothPlastic
wall.Parent = folder
local squid = Instance.new("Part")
squid.Name = "StandInSquid"
squid.Anchored = true
squid.CanCollide = false
squid.Shape = Enum.PartType.Ball
squid.Size = Vector3.new(1.6, 0.6, 1.6)
squid.Color = INK
squid.Transparency = 0.5
squid.Parent = folder
local bits = Instance.new("Folder")
bits.Name = "Vfx"
bits.Parent = folder

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { floor, wall }
local vfx = ShotVfx.new({
	Parent = bits,
	Camera = function(): Vector3?
		return workspace.CurrentCamera.CFrame.Position
	end,
	Ground = function(origin: Vector3, displacement: Vector3): Vector3?
		local hit = workspace:Raycast(origin, displacement, params)
		return if hit then hit.Position else nil
	end,
	Random = Random.new(11),
	Tier = "High",
})
local rng = Random.new(3)

-- FXController's playInk for a surface point (PlayOptions.Surface): every line faces `normal`.
local function playRecipe(name: string, point: Vector3, normal: Vector3, scale: number)
	for _, line in (FXConfig.Recipes :: any)[name].Ink do
		if line.Chance ~= nil and rng:NextNumber() >= line.Chance then
			continue
		end
		local origin = point + normal * (line.Offset or 0)
		local lineScale = (line.Scale or 1) * scale
		if line.Kind == "Set" then
			vfx:PlaySet(origin, normal, INK, line.Set, lineScale, math.huge)
		elseif line.Kind == "Globs" then
			local count = math.max(1, math.floor((line.Count or 1) * scale + 0.5))
			vfx:Globs(origin, normal, INK, count, lineScale, line.Speed, line.Spread, line.Land)
		end
	end
end

local CYCLE = 2.6
task.spawn(function()
	local started = os.clock()
	local cycleStart = -math.huge
	local phase = 0
	local nextWake = 0
	local held = false
	local parts, cframes = {}, {}
	while folder.Parent and not folder:GetAttribute("Stop") and os.clock() - started < 600 do
		local dt = RunService.Heartbeat:Wait()
		local holdAt = folder:GetAttribute("HoldAt")
		if held then
			if type(holdAt) ~= "number" then
				held = false
				folder:SetAttribute("Held", false)
				vfx:SetTimeScale(1)
				cycleStart = -math.huge
			end
			continue
		end
		local clock = os.clock()
		if cycleStart > -math.huge and type(holdAt) == "number" and clock - cycleStart >= holdAt then
			held = true
			folder:SetAttribute("Held", true)
			vfx:SetTimeScale(0)
			continue
		end
		if clock - cycleStart >= CYCLE then
			cycleStart = clock
			phase = 0
		end
		local t = clock - cycleStart
		local swimT = math.clamp(t, 0, 1.3)
		local position = START + SWIM * swimT
		squid.CFrame = CFrame.new(position + Vector3.new(0, 0.2, 0))
		if phase == 0 then
			playRecipe("FormSplash", START, Vector3.yAxis, 1)
			playRecipe("DiveSplash", Vector3.new(WALL_X, Y + 7, 6), -Vector3.xAxis, 1)
			nextWake = 0.1
			phase = 1
		elseif phase == 1 and t >= nextWake and t < 1.3 then
			nextWake += 0.1
			playRecipe("SwimWake", position, Vector3.yAxis, 1)
		elseif phase == 1 and t >= 1.3 then
			playRecipe("FormSplash", position, Vector3.yAxis, 0.6)
			phase = 2
		end
		table.clear(parts)
		table.clear(cframes)
		vfx:Step(dt, parts, cframes)
		if #parts > 0 then
			workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
		end
		folder:SetAttribute("T", t)
	end
	vfx:Destroy()
	folder:Destroy()
end)
return ("squid preview running at y %d, cycle %.1f s"):format(Y, CYCLE)
