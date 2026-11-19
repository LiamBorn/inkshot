--!strict
-- Edit-mode preview of the Super Jump ink (run with execute_luau, Edit): a floor at y = 700 and, every CYCLE seconds,
-- one jump from A to B through the REAL JumpMarkers + ShotVfx (the charge marker at B, the launch at A, the flight on
-- the server's arc with a stand-in squid, the landing), seen as an observer (not the local jumper).
-- Freeze a moment: Workspace.TeleportVfxPreview:SetAttribute("HoldAt", <cycle seconds>) (particles, bits and trails
-- hold; "Held" turns true), clear it to go on. Stop: SetAttribute("Stop", true) (everything is removed; the folder
-- and the markers' folder are not Archivable). Layout and timing only: Edit mode drops frames (one-shot emits can
-- go missing) and frozen trails mis-shade; judge colour in a playtest.
local RunService = game:GetService("RunService")
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local fresh = F.new()
local Client = game.StarterPlayer.StarterPlayerScripts.Client
local ShotVfx = fresh:Require(Client.Rendering.ProjectileRenderer.ShotVfx)
local JumpMarkers = fresh:Require(Client.Controllers.MapController.JumpMarkers)
local PlayerConfig = fresh:Require(game.ReplicatedStorage.Shared.Config.PlayerConfig)

local old = workspace:FindFirstChild("TeleportVfxPreview")
if old then
	old:SetAttribute("Stop", true)
	task.wait(0.2)
	old:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = "TeleportVfxPreview"
folder.Archivable = false
folder.Parent = workspace

local Y = 700
local INK = Color3.fromHex(folder:GetAttribute("Hex") or "#ff8a14")
local A = Vector3.new(0, Y + 0.5, 0)
local B = Vector3.new(90, Y + 0.5, 60)
local floor = Instance.new("Part")
floor.Name = "Floor"
floor.Anchored = true
floor.Size = Vector3.new(260, 1, 260)
floor.CFrame = CFrame.new(45, Y, 30)
floor.Color = Color3.fromRGB(196, 200, 210)
floor.Material = Enum.Material.Concrete
floor.Parent = folder
local squid = Instance.new("Part")
squid.Name = "StandInSquid"
squid.Anchored = true
squid.CanCollide = false
squid.Shape = Enum.PartType.Ball
squid.Size = Vector3.new(2, 2, 2)
squid.Color = INK
squid.Parent = folder
local bits = Instance.new("Folder")
bits.Name = "Vfx"
bits.Parent = folder

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { floor }
local vfx = ShotVfx.new({
	Parent = bits,
	Camera = function(): Vector3?
		return workspace.CurrentCamera.CFrame.Position
	end,
	Ground = function(origin: Vector3, displacement: Vector3): Vector3?
		local hit = workspace:Raycast(origin, displacement, params)
		return if hit then hit.Position else nil
	end,
	Random = Random.new(7),
	Tier = "High",
})
local effects = {
	Carry = function(key, position, color, preset)
		vfx:Carry(key, position, color, preset)
	end,
	Drop = function(key)
		vfx:Drop(key)
	end,
	Drip = function(position, velocity, color, width, style)
		vfx:Drip(position, velocity, color, width, style)
	end,
	Splat = function(position, normal, color, size)
		vfx:Impact(position, normal, color, size)
	end,
	Ring = function(center, radius, color)
		vfx:Ring(center, radius, color)
	end,
	Spray = function(position, direction, color, set, scale, range)
		vfx:PlaySet(position, direction, color, set, scale, range)
	end,
	Field = function(key, position, radius, color, preset)
		vfx:Field(key, position, radius, color, preset)
	end,
	Muzzle = function(position, direction, color, scale)
		vfx:Muzzle(position, direction, color, 1, scale)
	end,
}
local markers = JumpMarkers.new(nil, effects, function()
	return 99 -- an observer: the jump (id 1) is someone else's
end)
local markerFolder = workspace:FindFirstChild("InkSuperJumpMarkers")
if markerFolder then
	markerFolder.Archivable = false
end

local CFG = PlayerConfig.SuperJump
local DURATION = CFG.FlightBase + math.min(CFG.FlightExtraMax, (B - A).Magnitude * CFG.FlightPerStud)
local CYCLE = 1.0 + CFG.ChargeTime + DURATION + 1.6

task.spawn(function()
	local started = os.clock()
	local cycleStart = -math.huge
	local phase = 0
	local launchAt = 0
	local held = false
	local saved: { [Trail]: number } = {}
	local parts, cframes = {}, {}
	while folder.Parent and not folder:GetAttribute("Stop") and os.clock() - started < 600 do
		local dt = RunService.Heartbeat:Wait()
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
		local clock = os.clock()
		if cycleStart > -math.huge and type(holdAt) == "number" and clock - cycleStart >= holdAt then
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
		local now = workspace:GetServerTimeNow()
		if clock - cycleStart >= CYCLE then
			cycleStart = clock
			phase = 0
		end
		local t = clock - cycleStart
		if phase == 0 then
			markers:OnEvent({ CombatantId = 1, Phase = "Charge", From = A, To = B, StartTime = now }, INK)
			phase = 1
		elseif phase == 1 and t >= CFG.ChargeTime then
			launchAt = now
			markers:OnEvent({ CombatantId = 1, Phase = "Launch", From = A, To = B, StartTime = now, LandTime = now + DURATION }, INK)
			phase = 2
		elseif phase == 2 and now >= launchAt + DURATION then
			markers:OnEvent({ CombatantId = 1, Phase = "Land", To = B, StartTime = launchAt }, INK)
			phase = 3
		end
		if phase == 2 then
			squid.CFrame = CFrame.new(JumpMarkers.arcPoint(A, B, launchAt, launchAt + DURATION, now) + Vector3.new(0, 1.2, 0))
		else
			squid.CFrame = CFrame.new((if phase == 3 then B else A) + Vector3.new(0, 1, 0))
		end
		markers:Step(now)
		table.clear(parts)
		table.clear(cframes)
		vfx:Step(dt, parts, cframes)
		if #parts > 0 then
			workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
		end
		folder:SetAttribute("T", t)
	end
	markers:Destroy()
	vfx:Destroy()
	folder:Destroy()
end)
return ("preview running: A %s -> B %s, flight %.2f s, cycle %.2f s"):format(tostring(A), tostring(B), DURATION, CYCLE)
