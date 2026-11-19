--!strict
-- Edit-mode preview of the shot VFX (run with execute_luau, Edit; Studio must be drawing): a floor and a wall at
-- y = 700, a dummy "Enemy", and every CYCLE seconds three ink rounds (floor / wall / body) plus a charger ribbon,
-- through ShotVfx exactly as ProjectileRenderer drives it (straight 160 studs/s rounds, drips every 7 studs).
-- Stop: Workspace.ShotVfxPreview:SetAttribute("Stop", true) or delete the folder (not Archivable: never saved).
-- Attributes: "T" cycle time; "HoldAt" = a cycle time to freeze at (particles + bits frozen, trails held) until
-- cleared; "Held" while frozen; "Colors" = "Lime" | "Magenta" | "Both" (default Both, alternating); "Hex" = any ink
-- ("#ff8a14" tangerine) instead.
local RunService = game:GetService("RunService")
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local fresh = F.new()
local Rendering = game.StarterPlayer.StarterPlayerScripts.Client.Rendering
local ShotVfx = fresh:Require(Rendering.ProjectileRenderer.ShotVfx)
local ShotVfxConfig = fresh:Require(game.ReplicatedStorage.Shared.Config.ShotVfxConfig)

local old = workspace:FindFirstChild("ShotVfxPreview")
if old then
	old:SetAttribute("Stop", true)
	old:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = "ShotVfxPreview"
folder.Archivable = false
folder.Parent = workspace

local Y = 700
local function block(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Parent = folder
	return p
end
local floor = block("Floor", Vector3.new(120, 1, 120), CFrame.new(0, Y - 0.5, 0), Color3.fromRGB(196, 200, 210), Enum.Material.Concrete)
local wall = block("Wall", Vector3.new(120, 24, 1), CFrame.new(0, Y + 12, -30), Color3.fromRGB(220, 214, 200), Enum.Material.Plaster)
local enemy = block("Enemy", Vector3.new(2.4, 5, 1.6), CFrame.new(10, Y + 2.5, -6), Color3.fromRGB(70, 90, 120))
local bits = Instance.new("Folder")
bits.Name = "Vfx"
bits.Parent = folder

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { floor, wall, enemy }
local function cast(origin: Vector3, displacement: Vector3): RaycastResult?
	return workspace:Raycast(origin, displacement, params)
end

local roundPool: { BasePart } = {}
local vfx = ShotVfx.new({
	Parent = bits,
	ReleaseRound = function(part: BasePart)
		table.insert(roundPool, part)
	end,
	Ground = function(origin: Vector3, displacement: Vector3): Vector3?
		local hit = cast(origin, displacement)
		return if hit then hit.Position else nil
	end,
	Random = Random.new(11),
	Tier = workspace:GetAttribute("ShotVfxTier") or "High",
})

local LIME = Color3.fromHex("#a6f01a")
local MAGENTA = Color3.fromHex("#e02cd8")
local RADIUS = 0.6
local WIDTH = math.max(0.6, RADIUS * 2)
local HEAD = ShotVfxConfig.Head.Scale

local function newRound(): BasePart
	local part = table.remove(roundPool)
	if part then
		return part
	end
	local p = Instance.new("Part")
	p.Name = "Round"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Reflectance = 0.12
	p.Size = Vector3.one
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	vfx:DecorateRound(p)
	p.Parent = bits
	return p
end

type Shot = { Part: BasePart, Position: Vector3, Velocity: Vector3, Color: Color3, Drawn: boolean, Drip: number, Alive: boolean }
local shots: { Shot } = {}

local function fire(from: Vector3, to: Vector3, color: Color3)
	local part = newRound()
	local mesh = part:FindFirstChildOfClass("SpecialMesh") :: SpecialMesh
	mesh.Scale = Vector3.new(WIDTH, WIDTH, WIDTH * 2.4) * HEAD
	part.Color = color
	vfx:PrepareRound(part, RADIUS, color)
	local velocity = (to - from).Unit * 160
	table.insert(shots, { Part = part, Position = from, Velocity = velocity, Color = color, Drawn = false, Drip = 7 - 5, Alive = true })
end

local CYCLE = 1.3
task.spawn(function()
	local started = os.clock()
	local cycleStart = -math.huge
	local cycle = 0
	local held = false
	local saved: { [Trail]: number } = {}
	while folder.Parent and not folder:GetAttribute("Stop") and os.clock() - started < 600 do
		local dt = RunService.Heartbeat:Wait()
		local now = os.clock()
		local holdAt = folder:GetAttribute("HoldAt")
		if held then
			if type(holdAt) ~= "number" then
				held = false
				folder:SetAttribute("Held", false)
				vfx:SetTimeScale(1)
				for trail, lifetime in saved do
					trail.Lifetime = lifetime
				end
				table.clear(saved)
				cycleStart = -math.huge
			end
			continue
		end
		if type(holdAt) == "number" and cycleStart > -math.huge and now - cycleStart >= holdAt then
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
		if now - cycleStart >= CYCLE then
			cycleStart = now
			cycle += 1
			local mode = folder:GetAttribute("Colors") or "Both"
			local hex = folder:GetAttribute("Hex")
			local color = if type(hex) == "string" then Color3.fromHex(hex)
				elseif mode == "Lime" then LIME
				elseif mode == "Magenta" then MAGENTA
				elseif cycle % 2 == 0 then MAGENTA
				else LIME
			local muzzle = Vector3.new(-4, Y + 3.2, 34)
			fire(muzzle, Vector3.new(-6, Y, -4), color) -- floor
			fire(muzzle + Vector3.new(1, 0.3, 0), Vector3.new(-14, Y + 6, -29.5), color) -- wall
			fire(muzzle + Vector3.new(2, 0.2, 0), enemy.Position + Vector3.new(0, 1, 0), color) -- body
			if cycle % 2 == 1 then
				local from = Vector3.new(14, Y + 3.4, 34)
				local hit = cast(from, (Vector3.new(22, Y + 8, -30) - from) * 1.2)
				local to = if hit then hit.Position else Vector3.new(22, Y + 8, -30)
				vfx:Beam(from, to, color, 0.32)
				if hit then
					vfx:Impact(hit.Position, hit.Normal, color, 2.6, false)
				end
			end
		end
		folder:SetAttribute("T", now - cycleStart)
		-- rounds: straight flight, drips every 7 studs, impact at the first hit
		local parts: { BasePart } = {}
		local cframes: { CFrame } = {}
		for _, shot in shots do
			if shot.Alive then
				local step = shot.Velocity * dt
				local hit = cast(shot.Position, step)
				if hit then
					shot.Alive = false
					local body = hit.Instance == enemy
					vfx:Impact(hit.Position, if body then -shot.Velocity.Unit else hit.Normal, shot.Color, 3.4, body)
					vfx:RetireRound(shot.Part, hit.Position)
				else
					shot.Position += step
					local cf = CFrame.lookAt(shot.Position, shot.Position + shot.Velocity)
					if not shot.Drawn then
						shot.Drawn = true
						vfx:StartTrail(shot.Part, cf)
					else
						shot.Drip += step.Magnitude
						if shot.Drip >= 7 then
							shot.Drip %= 7
							vfx:Drip(shot.Position, shot.Velocity, shot.Color, WIDTH * HEAD)
						end
					end
					table.insert(parts, shot.Part)
					table.insert(cframes, cf)
				end
			end
		end
		for index = #shots, 1, -1 do
			if not shots[index].Alive then
				table.remove(shots, index)
			end
		end
		vfx:Step(dt, parts, cframes)
		if #parts > 0 then
			workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
		end
		local stats = vfx:GetStats()
		folder:SetAttribute("Stats", string.format("imp %d drips %d blobs %d beams %d retiring %d banks %d em %d fb %s", stats.Impacts, stats.Drips, stats.Blobs, stats.Beams, stats.Retiring, stats.Banks, stats.Emitters, table.concat(stats.Fallbacks, ",")))
	end
	vfx:Destroy()
end)
return "preview running"
