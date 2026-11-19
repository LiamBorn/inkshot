--!strict
-- MatchEnd/Lineup (match end build, helper C, 2026-10-09; reference/match_end/CONTRACT.md §8): the 3D stage maths of
-- MatchHud.Models.Lineup. Rays and projections agree with Roblox's own camera; aimAt shows a point where asked; the
-- line-up's feet project back onto their card points within 1 px (the GUI origin included) on the floor plane, rank 1
-- nearest and facing the camera, the others turned in by MatchEndConfig.Lineup.TurnIn; the MVP fit puts the feet on
-- the area's bottom and the frame's top on its top, centred across it, at 16:9, 4:3 and on a phone.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local MatchEndConfig = require(ReplicatedStorage.Shared.Config.MatchEndConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local Lineup = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Models.Lineup)

local VIEWPORT = Vector2.new(1920, 1080)
local FOV = 50
local TURN = MatchEndConfig.Lineup.TurnIn
local SPOT = Vector3.new(12, 3, -40)
-- the design's feet points (GUI pixels below a 58 px top bar)
local ORIGIN = Vector2.new(0, 58)
local CARDS = {
	Vector2.new(960, 742),
	Vector2.new(681, 693),
	Vector2.new(1239, 693),
	Vector2.new(402, 644),
	Vector2.new(1518, 644),
}

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function degreesBetween(a: Vector3, b: Vector3): number
	return math.deg(math.acos(math.clamp(flat(a).Unit:Dot(flat(b).Unit), -1, 1)))
end

-- A line-up camera 16 studs in front of SPOT (toward +Z) and 6.5 up, aimed so SPOT lands on card 1.
local function lineupCamera(origin: Vector2): CFrame
	return Lineup.aimAt(SPOT + Vector3.new(0, 6.5, 16), SPOT, CARDS[1] + origin, FOV, VIEWPORT)
end

return function(t: TestKit.Context)
	t.describe("rays and projections", function()
		t.it("project inverts rayDirection, anywhere on screen", function()
			local camera = CFrame.lookAt(Vector3.new(4, 9, 25), Vector3.new(-3, 2, 0))
			for _, point in { Vector2.new(0, 0), Vector2.new(960, 540), Vector2.new(1700, 120), Vector2.new(300, 1000) } do
				local direction = Lineup.rayDirection(camera, FOV, VIEWPORT, point)
				local world = camera.Position + direction * 37
				local back, depth = Lineup.project(camera, FOV, VIEWPORT, world)
				t.expect(back).toBeCloseTo(point, 1e-3)
				t.expect(depth).toBeGreaterThan(0)
			end
		end)

		t.it("matches Roblox's camera (WorldToViewportPoint, ViewportPointToRay)", function()
			local camera = Workspace.CurrentCamera
			if camera == nil or camera.ViewportSize.X < 50 then
				return -- no camera to compare with
			end
			local savedCFrame, savedFov = camera.CFrame, camera.FieldOfView
			local ok, problem = pcall(function()
				camera.CFrame = CFrame.lookAt(Vector3.new(10, 7, 30), Vector3.new(0, 2, 0))
				camera.FieldOfView = 43
				local viewport = camera.ViewportSize
				for _, world in { Vector3.zero, Vector3.new(5, 3, -4), Vector3.new(-8, 1, 6) } do
					local roblox = camera:WorldToViewportPoint(world)
					local ours = Lineup.project(camera.CFrame, camera.FieldOfView, viewport, world)
					t.expect(ours).toBeCloseTo(Vector2.new(roblox.X, roblox.Y), 0.05)
				end
				for _, pixel in { Vector2.new(80, 60), viewport / 2, viewport - Vector2.new(40, 30) } do
					local ray = camera:ViewportPointToRay(pixel.X, pixel.Y)
					t.expect(Lineup.rayDirection(camera.CFrame, camera.FieldOfView, viewport, pixel)).toBeCloseTo(ray.Direction.Unit, 1e-4)
				end
			end)
			camera.CFrame, camera.FieldOfView = savedCFrame, savedFov
			if not ok then
				t.fail(tostring(problem))
			end
		end)

		t.it("aimAt shows the target at the asked pixel, with no roll", function()
			for _, case in {
				{ Vector3.new(3, 4, 20), Vector3.new(-2, 1, 0), Vector2.new(400, 800), 40 },
				{ Vector3.new(0, 12, 0), Vector3.new(5, 0, -20), Vector2.new(1500, 300), 70 },
				{ Vector3.new(-6, 2, 8), Vector3.new(-6, 2.5, -20), Vector2.new(960, 540), 50 },
			} do
				local camera = Lineup.aimAt(case[1], case[2], case[3], case[4], VIEWPORT)
				t.expect(camera.Position).toBeCloseTo(case[1], 1e-6)
				t.expect(Lineup.project(camera, case[4], VIEWPORT, case[2])).toBeCloseTo(case[3], 0.01)
				t.expect(math.abs(camera.RightVector.Y)).toBeLessThan(1e-6)
			end
		end)
	end)

	t.describe("the line-up", function()
		local function placed(origin: Vector2, points: { Vector2 }?): ({ CFrame? }, CFrame)
			local camera = lineupCamera(origin)
			return Lineup.place({
				Camera = camera,
				Fov = FOV,
				Viewport = VIEWPORT,
				Origin = origin,
				Points = points or CARDS,
				FloorY = SPOT.Y,
				TurnIn = TURN,
			}),
				camera
		end

		t.it("puts every player's feet on the floor plane, right above their card (within 1 px)", function()
			local feet, camera = placed(ORIGIN)
			t.expect(#feet).toBe(5)
			for rank, cframe in feet do
				local at = (cframe :: CFrame).Position
				t.expect(at.Y).toBeCloseTo(SPOT.Y, 1e-4)
				local screen = Lineup.project(camera, FOV, VIEWPORT, at)
				t.expect(screen).toBeCloseTo(CARDS[rank] + ORIGIN, 1)
			end
			t.expect((feet[1] :: CFrame).Position).toBeCloseTo(SPOT, 1e-3)
		end)

		t.it("takes the GUI origin into account (GUI pixels are not viewport pixels under a top bar)", function()
			local withInset, camera = placed(ORIGIN)
			local ignored = Lineup.place({
				Camera = camera,
				Fov = FOV,
				Viewport = VIEWPORT,
				Points = CARDS,
				FloorY = SPOT.Y,
				TurnIn = TURN,
			})
			-- the same camera without the origin puts everyone 58 px higher on screen: further away
			for rank = 1, 5 do
				local a = (withInset[rank] :: CFrame).Position
				local b = (ignored[rank] :: CFrame).Position
				t.expect((b - camera.Position).Magnitude).toBeGreaterThan((a - camera.Position).Magnitude + 1)
				t.expect(Lineup.project(camera, FOV, VIEWPORT, b)).toBeCloseTo(CARDS[rank], 1)
			end
		end)

		t.it("puts rank 1 nearest the camera, then 2 / 3, then 4 / 5 (the design's V)", function()
			local feet, camera = placed(ORIGIN)
			local function distance(rank: number): number
				return flat((feet[rank] :: CFrame).Position - camera.Position).Magnitude
			end
			t.expect(distance(1)).toBeLessThan(distance(2))
			t.expect(distance(1)).toBeLessThan(distance(3))
			t.expect(math.max(distance(2), distance(3))).toBeLessThan(math.min(distance(4), distance(5)))
			t.expect(distance(2)).toBeCloseTo(distance(3), 0.05)
			-- side by side: 2 and 4 on the camera's left, 3 and 5 on its right
			local right = camera.RightVector
			t.expect(((feet[2] :: CFrame).Position - SPOT):Dot(right)).toBeLessThan(-2)
			t.expect(((feet[4] :: CFrame).Position - SPOT):Dot(right)).toBeLessThan(((feet[2] :: CFrame).Position - SPOT):Dot(right))
			t.expect(((feet[3] :: CFrame).Position - SPOT):Dot(right)).toBeGreaterThan(2)
		end)

		t.it("has rank 1 face the camera and turns the others in by TurnIn toward the centre", function()
			local feet, camera = placed(ORIGIN)
			local centre = (feet[1] :: CFrame).Position
			for rank, cframe in feet do
				local at = (cframe :: CFrame).Position
				local look = (cframe :: CFrame).LookVector
				t.expect(math.abs(look.Y)).toBeLessThan(1e-6)
				local toCamera = camera.Position - at
				t.expect(degreesBetween(look, toCamera)).toBeCloseTo(TURN[rank] or 0, 0.01)
				if rank > 1 then
					-- turned toward rank 1's side: the look leans further toward the centre than the camera direction
					local toCentre = flat(centre - at).Unit
					t.expect(flat(look).Unit:Dot(toCentre)).toBeGreaterThan(flat(toCamera).Unit:Dot(toCentre))
				end
			end
		end)

		t.it("gives no feet to a card above the horizon, and places only the cards it gets", function()
			local camera = lineupCamera(ORIGIN)
			local result = Lineup.place({
				Camera = camera,
				Fov = FOV,
				Viewport = VIEWPORT,
				Origin = ORIGIN,
				Points = { CARDS[1], Vector2.new(960, 5) },
				FloorY = SPOT.Y,
				TurnIn = TURN,
			})
			t.expect(result[1]).never.toBeNil()
			t.expect(result[2]).toBeNil()
			local three = Lineup.place({
				Camera = camera,
				Fov = FOV,
				Viewport = VIEWPORT,
				Origin = ORIGIN,
				Points = { CARDS[1], CARDS[2], CARDS[3] },
				FloorY = SPOT.Y,
			})
			t.expect(#three).toBe(3)
		end)
	end)

	t.describe("the MVP fit", function()
		local area = MatchEndConfig.Mvp.Area
		for _, viewport in { Vector2.new(1920, 1080), Vector2.new(1024, 768), Vector2.new(812, 375) } do
			t.it(string.format("frames the character into Mvp.Area at %dx%d", viewport.X, viewport.Y), function()
				local feet = Vector3.new(-20, 4, 7)
				local fit = Lineup.fitMvp({
					Feet = feet,
					Toward = Vector3.new(1, 0, 1),
					Height = 6,
					EyeHeight = 2.6,
					Fov = 40,
					Viewport = viewport,
					Area = area,
				})
				local bottom = Lineup.project(fit.CFrame, 40, viewport, feet)
				local top = Lineup.project(fit.CFrame, 40, viewport, feet + Vector3.new(0, 6, 0))
				local middle = Lineup.project(fit.CFrame, 40, viewport, fit.Pivot)
				t.expect(bottom.Y / viewport.Y).toBeCloseTo(area.Y1, 0.01)
				t.expect(top.Y / viewport.Y).toBeCloseTo(area.Y0, 0.01)
				t.expect(middle.X / viewport.X).toBeCloseTo((area.X0 + area.X1) / 2, 0.01)
				t.expect(middle).toBeCloseTo(fit.Point, 0.5)
			end)
		end

		t.it("puts the camera EyeHeight above the feet on the Toward side, level, looking slightly up", function()
			local feet = Vector3.new(0, 1, 0)
			local fit = Lineup.fitMvp({
				Feet = feet,
				Toward = Vector3.new(0, 0, -3),
				Height = 6,
				EyeHeight = 2.6,
				Fov = 40,
				Viewport = VIEWPORT,
				Area = area,
			})
			local position = fit.CFrame.Position
			t.expect(position.Y).toBeCloseTo(feet.Y + 2.6, 1e-4)
			t.expect(position.Z).toBeLessThan(-5)
			t.expect(flat(position - feet).Magnitude).toBeCloseTo(fit.Distance, 1e-3)
			t.expect(math.abs(fit.CFrame.RightVector.Y)).toBeLessThan(1e-6)
			t.expect(fit.CFrame.LookVector.Y).toBeGreaterThan(0)
			t.expect(fit.CFrame.LookVector.Y).toBeLessThan(0.2)
		end)
	end)

	t.describe("helpers", function()
		t.it("turnIn turns toward the centre's side and keeps a flat unit vector", function()
			local facing = Vector3.new(0, 0, 1)
			local left = Lineup.turnIn(facing, Vector3.new(-5, 0, 0), 20)
			local right = Lineup.turnIn(facing, Vector3.new(5, 0, 0), 20)
			t.expect(left.X).toBeLessThan(0)
			t.expect(right.X).toBeGreaterThan(0)
			t.expect(left.Magnitude).toBeCloseTo(1, 1e-6)
			t.expect(degreesBetween(left, facing)).toBeCloseTo(20, 1e-3)
			t.expect(Lineup.turnIn(facing, Vector3.new(0, 0, 0), 20)).toBeCloseTo(facing, 1e-6)
		end)

		t.it("defaultCards scales the design's feet points to the viewport", function()
			local same = Lineup.defaultCards(Vector2.new(1920, 1080))
			t.expect(#same).toBe(5)
			t.expect(same[1]).toBeCloseTo(Lineup.DesignCards[1], 1e-6)
			local half = Lineup.defaultCards(Vector2.new(960, 540))
			t.expect(half[4]).toBeCloseTo(Lineup.DesignCards[4] / 2, 1e-6)
		end)
	end)
end
