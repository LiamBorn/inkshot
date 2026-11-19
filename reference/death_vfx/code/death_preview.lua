--!strict
-- Edit-mode preview of the death goo burst (run with execute_luau, Edit): a floor at y = 700 with the death paint
-- under the victim, a wall, and every CYCLE seconds three stand-in characters (blocks in the victim's ink) swell for
-- CharacterVisualConfig.Death.SwellTime and pop into DeathBurst's Ink lines, drawn through ShotVfx the way
-- FXController.playDeathBurst plays them: the Body set at the chest, the goo strings (killer's ink + the victim's),
-- the swirl ripple on the floor (or wall). One dies on the floor (in front of the camera), one on a wall, one in the air.
--
-- STAGE (default): the NEW ShotVfxConfig / ShotVfx / FXConfig / CharacterVisualConfig sources are fetched from scripts/push/server.py
-- (http://127.0.0.1:PORT/<Name>.lua = <work>/new) and run from temporary copies inside the preview folder, so nothing
-- live changes before the push. STAGE = false previews the live modules.
-- Workspace.DeathVfxPreview attributes: HoldAt (seconds after the pop: the NEXT cycle freezes there and "Held" turns
-- true; change or clear HoldAt to go on: the cycle restarts with the new value), Victim = true (the floor death seen from
-- 12 studs behind at chest height, camera-safe, like the victim's death cam), Stop = true. Layout and timing only (Edit drops frames; FXController's
-- mist puffs and the server's real paint are not drawn; colour: judge in a playtest).
local PORT = 8819
local STAGE = true
local KILLER = Color3.fromHex("#ff8a14")
local VICTIM = Color3.fromHex("#2f5bff")
local CYCLE = 3

local RunService = game:GetService("RunService")
local Http = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local fresh = F.new()

local old = workspace:FindFirstChild("DeathVfxPreview")
if old then
	old:SetAttribute("Stop", true)
	task.wait(0.2)
	old:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = "DeathVfxPreview"
folder.Archivable = false
folder.Parent = workspace

-- the modules: staged copies of the new sources (requires pointed at each other), or the live ones
local ShotVfx: any, FXConfig: any, VisualConfig: any
if STAGE then
	local staged = Instance.new("Folder")
	staged.Name = "Staged"
	staged.Parent = folder
	local function stage(name: string, patches: { { string } }): ModuleScript
		local source = Http:GetAsync(("http://127.0.0.1:%d/%s.lua"):format(PORT, name), true)
		for _, pair in patches do
			local a, b = pair[1], pair[2]
			local at = string.find(source, a, 1, true)
			assert(at ~= nil, name .. ": staging anchor missing: " .. a)
			source = string.sub(source, 1, at - 1) .. b .. string.sub(source, at + #a)
		end
		local module = Instance.new("ModuleScript")
		module.Name = name
		module.Parent = staged
		SES:UpdateSourceAsync(module, function()
			return source
		end)
		return module
	end
	local immutable = { "require(script.Parent.Parent.Core.Immutable)", "require(game:GetService(\"ReplicatedStorage\").Shared.Core.Immutable)" }
	stage("ShotVfxConfig", { immutable })
	local vfxModule = stage("ShotVfx", { { "require(ReplicatedStorage.Shared.Config.ShotVfxConfig)", "require(script.Parent.ShotVfxConfig)" } })
	local fxModule = stage("FXConfig", { immutable })
	local visualModule = stage("CharacterVisualConfig", {
		immutable,
		{ "require(script.Parent.PlayerConfig)", "require(game:GetService(\"ReplicatedStorage\").Shared.Config.PlayerConfig)" },
	})
	ShotVfx = fresh:Require(vfxModule)
	FXConfig = fresh:Require(fxModule)
	VisualConfig = fresh:Require(visualModule)
else
	ShotVfx = fresh:Require(game.StarterPlayer.StarterPlayerScripts.Client.Rendering.ProjectileRenderer.ShotVfx)
	FXConfig = fresh:Require(game.ReplicatedStorage.Shared.Config.FXConfig)
	VisualConfig = fresh:Require(game.ReplicatedStorage.Shared.Config.CharacterVisualConfig)
end
local DEATH = VisualConfig.Death or { SwellTime = 0, Swell = 0 }

-- the stage: a floor with the death paint, a wall
local Y = 700
local function block(name: string, size: Vector3, cframe: CFrame, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Parent = parent
	return part
end
local floor = block("Floor", Vector3.new(160, 1, 120), CFrame.new(0, Y, 10), Color3.fromRGB(196, 200, 210), folder)
local wall = block("Wall", Vector3.new(1, 30, 40), CFrame.new(20.5, Y + 15, 10), Color3.fromRGB(176, 180, 190), folder)
local paint = block("DeathPaint", Vector3.new(0.05, 13.6, 13.6), CFrame.new(0, Y + 0.53, 0) * CFrame.Angles(0, 0, math.rad(90)), KILLER, folder)
paint.Shape = Enum.PartType.Cylinder
paint.CanCollide = false
local bodies = Instance.new("Folder")
bodies.Name = "Bodies"
bodies.Parent = folder
local bits = Instance.new("Folder")
bits.Name = "Vfx"
bits.Parent = folder

-- a stand-in character: blocks around its chest, built in the victim's ink
type Body = { Parts: { { Part: Part, Size: Vector3, Offset: CFrame } }, Chest: CFrame, Axis: Vector3?, Ground: Vector3? }
local LAYOUT = {
	{ "Torso", Vector3.new(2, 2, 1), CFrame.new(0, 0, 0) },
	{ "Head", Vector3.new(1.2, 1.2, 1.2), CFrame.new(0, 1.6, 0) },
	{ "ArmL", Vector3.new(0.9, 2, 0.9), CFrame.new(-1.5, 0, 0) },
	{ "ArmR", Vector3.new(0.9, 2, 0.9), CFrame.new(1.5, 0, 0) },
	{ "LegL", Vector3.new(0.9, 2, 0.9), CFrame.new(-0.5, -2, 0) },
	{ "LegR", Vector3.new(0.9, 2, 0.9), CFrame.new(0.5, -2, 0) },
}
local function body(chest: CFrame, axis: Vector3?, ground: Vector3?): Body
	local made: Body = { Parts = {}, Chest = chest, Axis = axis, Ground = ground }
	for _, item in LAYOUT do
		local part = block(item[1], item[2], chest * item[3], VICTIM, bodies)
		part.CanCollide = false
		table.insert(made.Parts, { Part = part, Size = item[2], Offset = item[3] })
	end
	return made
end
local onFloor = body(CFrame.new(0, Y + 3.5, 0), Vector3.yAxis, Vector3.new(0, Y + 0.5, 0))
local onWall = body(CFrame.new(18.6, Y + 9, 6) * CFrame.Angles(0, 0, math.rad(90)), -Vector3.xAxis, Vector3.new(20, Y + 9, 6))
local inAir = body(CFrame.new(-14, Y + 10, 4), nil, nil) -- the ripple goes to the floor below (a raycast), as FXController does
local all = { onFloor, onWall, inAir }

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
	Random = Random.new(9),
	Tier = "High",
})

-- DeathBurst's Ink lines the way FXController.playInk draws them for playDeathBurst
local function burst(b: Body, cameraSafe: boolean)
	local recipe = FXConfig.Recipes.DeathBurst
	local chest = b.Chest.Position
	for _, line in recipe.Ink do
		local up = if line.Direction == "Up" then Vector3.yAxis else (b.Axis or Vector3.yAxis)
		local origin = chest
		if line.Ground then
			local at = b.Ground
			if at == nil then
				local hit = workspace:Raycast(chest + Vector3.new(0, 1, 0), Vector3.new(0, -30, 0), params)
				at = if hit then hit.Position else chest
			end
			origin = at :: Vector3
		end
		if line.Offset then
			origin += up * line.Offset
		end
		if line.Kind == "Set" then
			vfx:PlaySet(origin, up, KILLER, line.Set, line.Scale or 1, math.huge)
		elseif line.Kind == "Goo" then
			vfx:GooBurst(origin, b.Axis, KILLER, VICTIM, line.Preset, line.Scale or 1, cameraSafe)
		elseif line.Kind == "Globs" then
			vfx:Globs(origin, up, KILLER, line.Count or 1, line.Scale or 1, line.Speed, line.Spread, line.Land)
		elseif line.Kind == "Ring" then
			vfx:Ring(origin, (line.Radius or 5) * (line.Scale or 1), KILLER)
		end
	end
end

local function pose(b: Body, scale: number, visible: boolean)
	for _, item in b.Parts do
		item.Part.Transparency = if visible then 0 else 1
		item.Part.Size = item.Size * scale
		item.Part.CFrame = b.Chest * CFrame.new(item.Offset.Position * scale) * item.Offset.Rotation
	end
end

local camera = workspace.CurrentCamera
local function placeCamera()
	if folder:GetAttribute("Victim") then
		camera.CFrame = CFrame.lookAt(Vector3.new(0, Y + 4.5, -12), Vector3.new(0, Y + 3.5, 0))
	else
		camera.CFrame = CFrame.lookAt(Vector3.new(-2, Y + 9, -30), Vector3.new(2, Y + 4, 2))
	end
end
placeCamera()

local function run()
	local started = os.clock()
	local cycleStart = -math.huge
	local popped = false
	local popAt = 0
	local held = false
	local holdThisCycle: number? = nil -- HoldAt as it was when this cycle started
	local saved: { [Trail]: number } = {}
	local parts, cframes = {}, {}
	while folder.Parent and not folder:GetAttribute("Stop") and os.clock() - started < 900 do
		local dt = RunService.Heartbeat:Wait()
		local holdAt = folder:GetAttribute("HoldAt")
		if held then
			if holdAt ~= holdThisCycle then
				held = false
				folder:SetAttribute("Held", false)
				vfx:SetTimeScale(1)
				for trail, lifetime in saved do
					trail.Lifetime = lifetime
				end
				table.clear(saved)
				-- the frozen cycle's ink goes: its bursts would still count as showing (the effect clock stood still),
				-- and the next ones would be drawn thin
				vfx:Clear()
				cycleStart = -math.huge
				popped = false
				holdThisCycle = nil
			end
			continue
		end
		local clock = os.clock()
		if popped and holdThisCycle ~= nil and clock - popAt >= (holdThisCycle :: number) then
			held = true
			folder:SetAttribute("Held", true)
			vfx:SetTimeScale(0)
			for _, d in bits:GetDescendants() do
				if d:IsA("Trail") then
					saved[d] = d.Lifetime
					d.Lifetime = 30
				end
			end
			continue
		end
		if clock - cycleStart >= CYCLE then
			cycleStart = clock
			popped = false
			holdThisCycle = if type(holdAt) == "number" then holdAt else nil
			placeCamera()
		end
		local t = clock - cycleStart
		if not popped then
			local swell = 1 + DEATH.Swell * math.min(1, t / math.max(DEATH.SwellTime, 1e-3))
			for _, b in all do
				pose(b, swell, true)
			end
			if t >= DEATH.SwellTime then
				popped = true
				popAt = clock
				for _, b in all do
					pose(b, 1, false)
					burst(b, b == onFloor and folder:GetAttribute("Victim") == true)
				end
			end
		end
		table.clear(parts)
		table.clear(cframes)
		vfx:Step(dt, parts, cframes)
		if #parts > 0 then
			workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
		end
		folder:SetAttribute("T", t)
		folder:SetAttribute("SincePop", if popped then clock - popAt else -1)
		local stats = vfx:GetStats()
		folder:SetAttribute("Goo", stats.Goo)
		folder:SetAttribute("Carried", stats.Carried)
	end
	vfx:Destroy()
	folder:Destroy()
end
task.spawn(function()
	local ok, err = pcall(run)
	if not ok and folder.Parent then
		folder:SetAttribute("Error", tostring(err)) -- the loop died: say why
	end
end)
return ("death preview running at y %d (%s modules), cycle %d s"):format(Y, if STAGE then "staged" else "live", CYCLE)
