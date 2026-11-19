--!strict
--[[
	SuperJump/Map/JumpMarkers — (teleport, 2026-10-09) the Super Jump's ink in JumpMarkers (MapController), with
	recorded effects: the arc it falls back on is the server's (SuperJumpMath); the charge's marker (ink column field +
	swirl ripples, following the teammate); the launch (splash + ripple); the flight (trail on the visible body,
	teardrops, goo; a thin trail for the local jumper); the landing once the jumper comes down (big splat, glob ring,
	ripple); a cancel (no landing); and the old light column without effects.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local ShotVfxConfig = require(ReplicatedStorage.Shared.Config.ShotVfxConfig)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local JumpMarkers = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController.JumpMarkers) :: any
local SuperJumpMath = require(ServerScriptService.Server.Services.SuperJumpService.SuperJumpMath) :: any

local CONFIG = PlayerConfig.SuperJump
local INK = ShotVfxConfig.SuperJump
local COLOR = Color3.fromHex("#a6f01a")
local DT = 1 / 60
local UP = Vector3.yAxis

type Calls = { [string]: { { any } } }

local function recorder(): (Calls, any)
	local calls: Calls = { Carry = {}, Drop = {}, Drip = {}, Splat = {}, Ring = {}, Spray = {}, Field = {}, Muzzle = {} }
	local effects: { [string]: any } = {}
	for name in calls do
		effects[name] = function(...: any)
			table.insert(calls[name], table.pack(...))
		end
	end
	return calls, effects
end

-- calls of `list` whose argument `index` is `value`
local function count(list: { { any } }, index: number, value: any): number
	local n = 0
	for _, args in list do
		if args[index] == value then
			n += 1
		end
	end
	return n
end

local function near(a: Vector3, b: Vector3, eps: number): boolean
	return (a - b).Magnitude <= eps
end

return function(t: TestKit.Context)
	t.describe("JumpMarkers super jump ink (teleport)", function()
		local A = Vector3.new(0, 2, 0)
		local B = Vector3.new(90, 2, 60)

		t.it("falls back on the server's arc (SuperJumpMath)", function()
			local plan = SuperJumpMath.PlanFlight(A, B)
			for _, k in { 0, 0.2, 0.447, 0.5, 0.8, 1 } do
				local expected = A:Lerp(B, SuperJumpMath.HorizontalEase(k)) + UP * SuperJumpMath.Lift(k, plan.Apex)
				local got = JumpMarkers.arcPoint(A, B, 10, 10 + plan.Duration, 10 + k * plan.Duration)
				t.expect(near(got, expected, 1e-4)).toBe(true)
			end
			t.expect(near(JumpMarkers.arcPoint(A, B, 10, 10, 10), B, 1e-6)).toBe(true) -- no duration: landed
			t.expect(near(JumpMarkers.arcPoint(A, B, 10, 11, 99), B, 1e-6)).toBe(true)
		end)

		t.it("marks the landing with an ink column and swirl ripples that follow the teammate", function()
			local calls, effects = recorder()
			local teammate = B
			local markers = JumpMarkers.new(function(id: number): Vector3?
				return if id == 9 then teammate else nil
			end, effects, function(): number?
				return 1
			end)
			local t0 = Workspace:GetServerTimeNow()
			markers:OnEvent({ CombatantId = 3, Phase = "Charge", From = A, To = B, StartTime = t0, TargetCombatantId = 9 }, COLOR)
			markers:Step(t0 + DT)
			t.expect(#calls.Field).toBe(1)
			local field = calls.Field[1]
			t.expect(field[1]).toBe("jumpmarker:3")
			t.expect(field[3]).toBe(CONFIG.MarkerRadius)
			t.expect(field[4]).toBe(COLOR)
			t.expect(field[5]).toBe(INK.Field)
			t.expect(count(calls.Spray, 4, "JumpRipple")).toBe(1) -- the first ripple at once
			teammate = B + Vector3.new(5, 0, 0)
			markers:Step(t0 + 2 * DT)
			t.expect(near(calls.Field[2][2], teammate, 1e-6)).toBe(true) -- it follows the teammate
			t.expect(count(calls.Spray, 4, "JumpRipple")).toBe(1) -- the next only after PulseEvery.Charge
			markers:Step(t0 + DT + INK.PulseEvery.Charge + 0.01)
			t.expect(count(calls.Spray, 4, "JumpRipple")).toBe(2)
			-- the light column is replaced; the ring (the warning) stays
			local folder = Workspace:FindFirstChild("InkSuperJumpMarkers")
			t.expect(folder).never.toBeNil()
			local column = (folder :: Instance):FindFirstChild("Column") :: CylinderHandleAdornment
			local ring = (folder :: Instance):FindFirstChild("Ring") :: CylinderHandleAdornment
			t.expect(column.Visible).toBe(false)
			t.expect(ring.Visible).toBe(true)
			t.expect(#calls.Carry).toBe(0) -- no flight before the launch
			markers:Destroy()
		end)

		t.it("splashes at the launch, then trails ink, teardrops and goo along the flight", function()
			local calls, effects = recorder()
			local markers = JumpMarkers.new(function(): Vector3?
				return nil -- not streamed in: the arc
			end, effects, function(): number?
				return 1
			end)
			local t0 = Workspace:GetServerTimeNow()
			local landTime = t0 + 1.4
			markers:OnEvent({ CombatantId = 3, Phase = "Launch", From = A, To = B, StartTime = t0, LandTime = landTime }, COLOR)
			t.expect(#calls.Muzzle).toBe(1)
			t.expect(near(calls.Muzzle[1][1], A, 0.5)).toBe(true)
			t.expect(calls.Muzzle[1][2]).toBe(UP)
			t.expect(calls.Muzzle[1][4]).toBe(INK.LaunchScale)
			t.expect(count(calls.Spray, 4, "JumpRipple")).toBe(1)
			local frames = math.floor(1.2 / DT)
			for frame = 1, frames do
				markers:Step(t0 + frame * DT)
			end
			t.expect(#calls.Carry).toBe(frames)
			t.expect(calls.Carry[1][1]).toBe("superjump:3")
			t.expect(calls.Carry[1][4]).toBe(INK.Trail)
			local at = calls.Carry[30]
			local expected = JumpMarkers.arcPoint(A, B, t0, landTime, t0 + 30 * DT) + UP * INK.Lift
			t.expect(near(at[2], expected, 1e-4)).toBe(true)
			t.expect(count(calls.Spray, 4, "JumpTrail")).toBeGreaterThan(frames / 3) -- the dotted arc
			t.expect(count(calls.Drip, 5, "JumpGoo")).toBeGreaterThan(5)
			t.expect(count(calls.Drip, 5, "JumpGoo")).toBeLessThan(frames)
			t.expect(#calls.Splat).toBe(0)
			t.expect(#calls.Drop).toBe(0)
			markers:Destroy()
			t.expect(count(calls.Drop, 1, "superjump:3")).toBe(1) -- Destroy lets the trail go
		end)

		t.it("gives the local jumper a thin trail", function()
			local calls, effects = recorder()
			local markers = JumpMarkers.new(nil, effects, function(): number?
				return 3
			end)
			local t0 = Workspace:GetServerTimeNow()
			markers:OnEvent({ CombatantId = 3, Phase = "Launch", From = A, To = B, StartTime = t0, LandTime = t0 + 1.4 }, COLOR)
			markers:Step(t0 + DT)
			t.expect(calls.Carry[1][4]).toBe(INK.SelfTrail)
			markers:Destroy()
		end)

		t.it("lands when the visible jumper comes down (or LandWait after the Land event)", function()
			local calls, effects = recorder()
			local body: Vector3? = nil
			local markers = JumpMarkers.new(function(id: number): Vector3?
				return if id == 3 then body else nil
			end, effects, nil)
			local t0 = Workspace:GetServerTimeNow()
			markers:OnEvent({ CombatantId = 3, Phase = "Launch", From = A, To = B, StartTime = t0 - 1.2, LandTime = t0 + 0.1 }, COLOR)
			body = B + Vector3.new(0, 12, 0) -- still in the air (the body replicates behind the event)
			markers:Step(t0 - 0.02)
			markers:OnEvent({ CombatantId = 3, Phase = "Land", To = B, StartTime = t0 - 1.2 }, COLOR)
			markers:Step(t0 + 0.05)
			t.expect(#calls.Splat).toBe(0)
			body = B + Vector3.new(0, 1, 0) -- down
			markers:Step(t0 + 0.08)
			t.expect(#calls.Splat).toBe(1)
			local splat = calls.Splat[1]
			t.expect(splat[1]).toBe(B)
			t.expect(splat[2]).toBe(UP)
			t.expect(splat[4]).toBe(INK.LandSize)
			t.expect(INK.LandSize >= ShotVfxConfig.Impact.BigSize).toBe(true) -- the big splat
			t.expect(#calls.Ring).toBe(1)
			t.expect(calls.Ring[1][2]).toBe(CONFIG.MarkerRadius)
			t.expect(count(calls.Drop, 1, "superjump:3")).toBe(1)
			local ripples = count(calls.Spray, 4, "JumpRipple")
			markers:Step(t0 + 0.2)
			t.expect(#calls.Splat).toBe(1) -- once
			t.expect(#calls.Carry).toBe(2) -- nothing carried after the landing
			t.expect(count(calls.Spray, 4, "JumpRipple")).toBe(ripples)

			-- a body that never shows lands LandWait after the event
			local calls2, effects2 = recorder()
			local markers2 = JumpMarkers.new(function(): Vector3?
				return B + Vector3.new(0, 30, 0)
			end, effects2, nil)
			local t1 = Workspace:GetServerTimeNow()
			markers2:OnEvent({ CombatantId = 4, Phase = "Launch", From = A, To = B, StartTime = t1 - 1, LandTime = t1 }, COLOR)
			markers2:OnEvent({ CombatantId = 4, Phase = "Land", To = B, StartTime = t1 - 1 }, COLOR)
			markers2:Step(t1 + 0.05)
			t.expect(#calls2.Splat).toBe(0)
			markers2:Step(Workspace:GetServerTimeNow() + INK.LandWait + 0.02)
			t.expect(#calls2.Splat).toBe(1)
			markers:Destroy()
			markers2:Destroy()
		end)

		t.it("drops the trail without a landing when the jump is cancelled", function()
			local calls, effects = recorder()
			local markers = JumpMarkers.new(nil, effects, nil)
			local t0 = Workspace:GetServerTimeNow()
			markers:OnEvent({ CombatantId = 5, Phase = "Launch", From = A, To = B, StartTime = t0, LandTime = t0 + 1.4 }, COLOR)
			markers:Step(t0 + DT)
			markers:OnEvent({ CombatantId = 5, Phase = "Cancel", StartTime = t0 }, COLOR)
			markers:Step(t0 + 2 * DT)
			t.expect(count(calls.Drop, 1, "superjump:5")).toBe(1)
			t.expect(#calls.Splat).toBe(0)
			t.expect(#calls.Carry).toBe(1)
			markers:Destroy()
		end)

		t.it("keeps the old light column and ring pulses without effects", function()
			local markers = JumpMarkers.new(nil)
			local t0 = Workspace:GetServerTimeNow()
			markers:OnEvent({ CombatantId = 6, Phase = "Launch", From = A, To = B, StartTime = t0, LandTime = t0 + 1.4 }, COLOR)
			markers:Step(t0 + DT)
			local folder = Workspace:FindFirstChild("InkSuperJumpMarkers") :: Instance
			local column = folder:FindFirstChild("Column") :: CylinderHandleAdornment
			t.expect(column.Visible).toBe(true)
			local rings = 0
			for _, child in folder:GetChildren() do
				if child.Name == "Ring" and (child :: CylinderHandleAdornment).Visible then
					rings += 1
				end
			end
			t.expect(rings).toBe(2) -- the marker's ring + the first pulse
			t.expect(#markers:GetMarks()).toBe(1)
			markers:Destroy()
		end)
	end)
end
