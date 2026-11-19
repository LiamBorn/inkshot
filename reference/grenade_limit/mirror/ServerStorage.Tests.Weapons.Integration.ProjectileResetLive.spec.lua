--!strict
--[[
	Integration (playtest, Server datamodel, through the DevBridge):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "ProjectileResetLive" })

	(Chat 41) On the LIVE services: a projectile still in flight when the paint session changes (here
	TurfGridService:ResetPaint, as a match's Loading / Resetting does) is dropped — it never reaches the floor
	it was flying at, so no impact paint lands in the new session — while the same shot fired after the reset
	lands and paints. A registered bot owns the shots (no hits on combatants); the bot and the paint are
	cleaned up. Skipped in Edit mode.
]]

local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Keys = require(game:GetService("ReplicatedStorage").Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local FLIGHT = 25 -- studs above the floor, at 25 studs/s: about one second in flight

local function waitFor(predicate: () -> boolean, timeout: number): boolean
	local deadline = os.clock() + timeout
	while not predicate() do
		if os.clock() > deadline then
			return false
		end
		task.wait(0.05)
	end
	return true
end

return function(t: TestKit.Context)
	if
		not RunService:IsRunning()
		or not RunService:IsServer()
		or ServerScriptService.Server:GetAttribute(Keys.BootAttributes.BootState) ~= "Ready"
	then
		t.skip("ProjectileService reset (needs a playtest: Server datamodel)", function() end)
		return
	end
	local Services = ServerScriptService.Server.Services
	local CharacterService = require(Services.CharacterService) :: any
	local PaintService = require(Services.PaintService) :: any
	local ProjectileService = require(Services.ProjectileService) :: any
	local TurfGridService = require(Services.TurfGridService) :: any

	t.it("drops a shot in flight at a paint reset (no paint lands from it); the same shot after the reset paints", function()
		local floor: any = nil
		for _, surface in TurfGridService:GetSurfaces() do
			if surface.Kind == "Floor" and (floor == nil or surface.SizeU * surface.SizeV > floor.SizeU * floor.SizeV) then
				floor = surface
			end
		end
		if floor == nil then
			t.fail("no registered floor (the lobby map TestArena should be loaded between matches)")
			return
		end
		-- a spot of the floor with nothing above it within the flight (the arena has cover blocks)
		local target: Vector3? = nil
		for _, spot in { { 0.25, 0.25 }, { 0.75, 0.75 }, { 0.25, 0.75 }, { 0.75, 0.25 }, { 0.5, 0.15 }, { 0.5, 0.85 }, { 0.1, 0.5 }, { 0.9, 0.5 } } do
			local point = floor.Frame:PointToWorldSpace(Vector3.new(floor.SizeU * spot[1], floor.SizeV * spot[2], 0))
			local hit = Workspace:Raycast(point + floor.Normal * FLIGHT, -floor.Normal * (FLIGHT + 1))
			if hit ~= nil and (hit.Position - point).Magnitude < 0.5 then
				target = point
				break
			end
		end
		if target == nil then
			t.fail("no clear spot on the largest floor")
			return
		end
		local bot = CharacterService:RegisterBot("ResetProbe").Id
		local worldHits: { [number]: number } = {}
		local painted = 0
		local connections = {
			ProjectileService.ProjectileEvent:Connect(function(id: number, event: any)
				if event.Kind == "World" then
					worldHits[id] = (worldHits[id] or 0) + 1
				end
			end),
			PaintService.Painted:Connect(function(source: any)
				if source.CombatantId == bot then
					painted += 1
				end
			end),
		}
		local function shot(): number
			return ProjectileService:Spawn({
				OwnerId = bot,
				Origin = (target :: Vector3) + floor.Normal * FLIGHT,
				Velocity = -floor.Normal * FLIGHT,
				Params = { StraightTime = 5, Gravity = 0, Drag = 0, Lifetime = 3 },
				PaintOwnerId = 1,
				HitCombatants = false,
				ImpactPaint = { Radius = 3 },
			})
		end
		local ok, problem = pcall(function()
			local cancelledBefore = ProjectileService:GetStats().CancelledAtReset
			local stale = shot()
			t.expect(ProjectileService:IsActive(stale)).toBe(true)
			TurfGridService:ResetPaint() -- what a match's Loading / Resetting does
			t.expect(ProjectileService:IsActive(stale)).toBe(false)
			t.expect(ProjectileService:GetStats().CancelledAtReset - cancelledBefore >= 1).toBe(true)
			local fresh = shot()
			t.expect(waitFor(function()
				return not ProjectileService:IsActive(fresh)
			end, 4)).toBe(true)
			task.wait(0.2)
			t.expect(worldHits[stale]).toBeNil() -- never reached the floor
			t.expect(worldHits[fresh]).toBe(1) -- the same path does reach it
			t.expect(painted).toBe(1) -- only the shot fired after the reset painted
		end)
		for _, connection in connections do
			connection:Disconnect()
		end
		CharacterService:UnregisterBot(bot)
		TurfGridService:ResetPaint()
		if not ok then
			error(problem, 0)
		end
	end)
end
