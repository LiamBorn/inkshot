--!strict
-- MatchEnd/Top3Stage (Top 3 build, t3-stage, 2026-10-21; reference/top3_show/build/CONTRACT.md "Spot space" / "Stage"):
-- the Top 3 stage maths. Spot space and the end camera as the contract writes them; the 3-, 2- and 1-player
-- formations land on the Figma frame's plate anchors at 16:9; SecondSide "Left"; the camera's push-in, drift, kick,
-- reduced motion, own FOV and brought-in start; the drop-in times and the accelerating fall; the rank clips (lengths,
-- the emote hand-over, a loop holding, gun-ready after); the sway; the landing ink on the part clock (marker, trail,
-- one landing, a late start, low quality, reduced motion, Stop); and, once Shared.Maps.Top3Spots is in, that it agrees.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local MatchEndConfig = require(ReplicatedStorage.Shared.Config.MatchEndConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Hud = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud
local Lineup = require(Hud.Models.Lineup)
local Top3Stage = require(Hud.Models.Top3Stage)

local TOP3: any = (MatchEndConfig :: any).Top3
local CAMERA = TOP3.Camera
local VIEWPORT = Vector2.new(1920, 1080)
-- the Figma frame's plate anchors (each plate's centre x, FeetDown px below its top; PLAN §2 / §9 M3, mock-up LAYOUT)
local FIGMA = { Vector2.new(790 + 183.6, 791 + 40), Vector2.new(1277 + 183.6, 669 + 40), Vector2.new(303 + 183.6, 669 + 40) }
local TWO = { Vector2.new(730, 831), Vector2.new(1190, 709) }
local ONE = { Vector2.new(960, 831) }
local UP = Vector3.yAxis
local INK = Color3.fromRGB(162, 240, 12)

local TUNING: Top3Stage.InkTuning = {
	MarkerRadius = 6.4,
	Field = "JumpMarker",
	PulseEvery = 0.3,
	PulseScale = 1.8,
	Trail = "SuperJump",
	Lift = 1.2,
	DropsEvery = 1.6,
	GooEvery = 6,
	GooWidth = 1.5,
	LandSize = 6.5,
	LowLandSize = 5.5,
	RippleScale = 1.8,
	Range = 420,
}

type Call = { Name: string, Args: { any }, At: number }

-- A recording effects table; `clock()` stamps each call with the part time of the Step that made it.
local function recorder(clock: () -> number): (Top3Stage.Effects, { Call })
	local calls: { Call } = {}
	local function record(name: string): (...any) -> ()
		return function(...: any)
			table.insert(calls, { Name = name, Args = { ... }, At = clock() })
		end
	end
	local effects: any = {}
	for _, name in { "Carry", "Drop", "Drip", "Splat", "Ring", "Spray", "Field" } do
		effects[name] = record(name)
	end
	return effects :: Top3Stage.Effects, calls
end

local function named(calls: { Call }, name: string, set: string?): { Call }
	local found: { Call } = {}
	for _, call in calls do
		if call.Name == name and (set == nil or call.Args[4] == set) then
			table.insert(found, call)
		end
	end
	return found
end

local function spotAt(position: Vector3, facing: Vector3): CFrame
	return CFrame.lookAt(position, position + facing)
end

return function(t: TestKit.Context)
	t.describe("spot space", function()
		t.it("frames a spot as the contract writes it: right = Y x F, (x, y, z) -> P + right x + Y y + F z", function()
			local position = Vector3.new(5, 2, -3)
			local facing = Vector3.new(1, 0, 1).Unit
			local spot = spotAt(position, facing)
			local f, right = Top3Stage.axes(spot)
			t.expect(f).toBeCloseTo(facing, 1e-6)
			t.expect(right).toBeCloseTo(UP:Cross(facing), 1e-6)
			t.expect(Top3Stage.toWorld(spot, 1, 2, 3)).toBeCloseTo(position + right * 1 + UP * 2 + facing * 3, 1e-5)
			t.expect(Top3Stage.frame(spot).LookVector).toBeCloseTo(-facing, 1e-6)
			-- a tilted part only counts its flattened facing
			local tilted = spotAt(position, Vector3.new(1, 0.6, 1))
			t.expect((Top3Stage.axes(tilted))).toBeCloseTo(facing, 1e-6)
		end)

		t.it("puts the end camera at (Side, Height, Back), looking along -F pitched Pitch degrees down", function()
			local spot = spotAt(Vector3.new(10, 4, 20), Vector3.xAxis)
			local camera = Top3Stage.endCamera(spot, CAMERA)
			local f, right = Top3Stage.axes(spot)
			t.expect(camera.Position).toBeCloseTo(spot.Position + right * CAMERA.Side + UP * CAMERA.Height + f * CAMERA.Back, 1e-4)
			local look = camera.LookVector
			t.expect(look.Y).toBeCloseTo(-math.sin(math.rad(CAMERA.Pitch)), 1e-5)
			t.expect(Vector3.new(look.X, 0, look.Z).Unit).toBeCloseTo(-f, 1e-5)
			t.expect(camera.RightVector.Y).toBeCloseTo(0, 1e-6) -- no roll
		end)
	end)

	t.describe("formations", function()
		t.it("lands the 3-, 2- and 1-player formations on the Figma plate anchors at 16:9 (within 0.5 px)", function()
			for count, expected in { ONE, TWO, FIGMA } do
				local cards = Top3Stage.designCards(Top3Stage.formation(TOP3.Formation, count, "Right"), CAMERA, VIEWPORT)
				t.expect(#cards).toBe(count)
				for rank, point in cards do
					t.expect(point).toBeCloseTo(expected[rank], 0.5)
				end
			end
		end)

		t.it("swaps the 2nd and the 3rd for SecondSide Left (two players: mirrored round the camera's line)", function()
			local right = Top3Stage.formation(TOP3.Formation, 3, "Right")
			local left = Top3Stage.formation(TOP3.Formation, 3, "Left")
			t.expect(left[1]).toBe(right[1])
			t.expect(left[2]).toBe(right[3])
			t.expect(left[3]).toBe(right[2])
			local pair = Top3Stage.formation(TOP3.Formation, 2, "Left", CAMERA.Side)
			local cards = Top3Stage.designCards(pair, CAMERA, VIEWPORT)
			-- mirrored round the screen's centre line
			t.expect(cards[1].X).toBeCloseTo(VIEWPORT.X - TWO[1].X, 0.5)
			t.expect(cards[2].X).toBeCloseTo(VIEWPORT.X - TWO[2].X, 0.5)
			t.expect(cards[2].X).toBeLessThan(cards[1].X) -- the 2nd on the left
		end)

		t.it("stands a ray through a design card on the floor at its formation point (the stage's own solve)", function()
			local spot = spotAt(Vector3.new(-30, 6, 12), Vector3.new(-1, 0, 0.4).Unit)
			local camera = Top3Stage.endCamera(spot, CAMERA)
			local points = Top3Stage.formation(TOP3.Formation, 3, "Right")
			local placed = Lineup.place({
				Camera = camera,
				Fov = CAMERA.Fov,
				Viewport = VIEWPORT,
				Points = FIGMA,
				FloorY = spot.Position.Y,
			})
			for rank, point in points do
				t.expect((placed[rank] :: CFrame).Position).toBeCloseTo(Top3Stage.toWorld(spot, point.X, 0, point.Y), 0.05)
			end
		end)
	end)

	t.describe("the camera", function()
		local spot = spotAt(Vector3.new(0, 3, 0), Vector3.zAxis)

		t.it("starts StartBack farther, StartUp higher, StartOrbit round, at StartFov and StartPitch more pitch", function()
			local start, fov = Top3Stage.cameraAt(spot, CAMERA, 0)
			local expected = Top3Stage.frame(spot)
				* CFrame.Angles(0, math.rad(CAMERA.StartOrbit), 0)
				* CFrame.new(CAMERA.Side, CAMERA.Height + CAMERA.StartUp, CAMERA.Back + CAMERA.StartBack)
				* CFrame.Angles(-math.rad(CAMERA.Pitch + CAMERA.StartPitch), 0, 0)
			t.expect(start.Position).toBeCloseTo(expected.Position, 1e-4)
			t.expect(start.LookVector).toBeCloseTo(expected.LookVector, 1e-5)
			t.expect(fov).toBeCloseTo(CAMERA.StartFov, 1e-6)
		end)

		t.it("pushes in, eased in-out, to the end pose at PushTime; then drifts round the spot", function()
			local final = Top3Stage.endCamera(spot, CAMERA)
			local pushed, fov = Top3Stage.cameraAt(spot, CAMERA, CAMERA.PushTime)
			t.expect(pushed.Position).toBeCloseTo(final.Position, 1e-4)
			t.expect(pushed.LookVector).toBeCloseTo(final.LookVector, 1e-5)
			t.expect(fov).toBeCloseTo(CAMERA.Fov, 1e-6)
			local start = Top3Stage.cameraAt(spot, CAMERA, 0)
			local middle, middleFov = Top3Stage.cameraAt(spot, CAMERA, CAMERA.PushTime / 2)
			t.expect(middleFov).toBeCloseTo((CAMERA.Fov + CAMERA.StartFov) / 2, 1e-4)
			local early = Top3Stage.cameraAt(spot, CAMERA, CAMERA.PushTime * 0.1)
			-- eased: the first tenth moves far less than a tenth of the way
			t.expect((early.Position - start.Position).Magnitude).toBeLessThan((final.Position - start.Position).Magnitude * 0.05)
			t.expect((middle.Position - final.Position).Magnitude).toBeGreaterThan(0.1)
			-- the drift: DriftDegrees round the spot a quarter period after the push, the same distance out
			local quarter = CAMERA.PushTime + (math.pi / 2) / CAMERA.DriftRate
			local drifted = Top3Stage.cameraAt(spot, CAMERA, quarter)
			local function flat(v: Vector3): Vector3
				return Vector3.new(v.X, 0, v.Z)
			end
			local a = flat(final.Position - spot.Position)
			local b = flat(drifted.Position - spot.Position)
			t.expect(b.Magnitude).toBeCloseTo(a.Magnitude, 1e-4)
			t.expect(math.deg(math.acos(math.clamp(a.Unit:Dot(b.Unit), -1, 1)))).toBeCloseTo(CAMERA.DriftDegrees, 1e-3)
			t.expect(drifted.Position.Y).toBeCloseTo(final.Position.Y, 1e-5)
		end)

		t.it("kicks on the 1st's landing and shakes off over KickTime; reduced motion: the end pose, no drift or kick", function()
			local land = 2
			local plain = Top3Stage.cameraAt(spot, CAMERA, land + 0.1)
			local kicked = Top3Stage.cameraAt(spot, CAMERA, land + 0.1, { KickAt = land })
			local offset = (kicked.Position - plain.Position).Magnitude
			t.expect(offset).toBeGreaterThan(0.01)
			t.expect(offset).toBeLessThanOrEqual(CAMERA.Kick * math.sqrt(2) + 1e-6)
			t.expect(kicked.LookVector).toBeCloseTo(plain.LookVector, 1e-6) -- a shake, not a turn
			local after = Top3Stage.cameraAt(spot, CAMERA, land + CAMERA.KickTime + 0.01, { KickAt = land })
			t.expect(after).toBe(Top3Stage.cameraAt(spot, CAMERA, land + CAMERA.KickTime + 0.01))
			local final = Top3Stage.endCamera(spot, CAMERA)
			for _, l in { 0, 0.5, land + 0.1, 5 } do
				local still, fov = Top3Stage.cameraAt(spot, CAMERA, l, { Reduced = true, KickAt = land })
				t.expect(still).toBe(final)
				t.expect(fov).toBeCloseTo(CAMERA.Fov, 1e-6)
			end
		end)

		t.it("keeps the start's widening on a spot's own FOV and brings the start in by StartScale", function()
			local _, fov = Top3Stage.cameraAt(spot, CAMERA, 0, { Fov = 40 })
			t.expect(fov).toBeCloseTo(40 + CAMERA.StartFov - CAMERA.Fov, 1e-6)
			local final = Top3Stage.endCamera(spot, CAMERA)
			t.expect((Top3Stage.cameraAt(spot, CAMERA, 0, { StartScale = 0 }))).toBe(final)
			local half = Top3Stage.cameraAt(spot, CAMERA, 0, { StartScale = 0.5 })
			local full = Top3Stage.cameraAt(spot, CAMERA, 0)
			local function flat(v: Vector3): Vector3
				return Vector3.new(v.X, 0, v.Z)
			end
			t.expect(half.Position.Y - final.Position.Y).toBeCloseTo((full.Position.Y - final.Position.Y) / 2, 1e-4)
			t.expect(flat(half.Position - spot.Position).Magnitude).toBeLessThan(flat(full.Position - spot.Position).Magnitude)
		end)
	end)

	t.describe("the drop-in", function()
		t.it("times each rank: marker MarkerLead before, the fall FallTime before, the plate PlateDelay after", function()
			for rank = 1, 3 do
				local times = Top3Stage.times(TOP3, rank, 0.42)
				local land = TOP3.Land[rank]
				t.expect(times.Land).toBe(land)
				t.expect(times.Marker).toBeCloseTo(land - TOP3.MarkerLead, 1e-9)
				t.expect(times.Fall).toBeCloseTo(land - TOP3.FallTime, 1e-9)
				t.expect(times.Plate).toBeCloseTo(land + TOP3.PlateDelay, 1e-9)
				t.expect(times.Clip).toBeCloseTo(land + 0.42, 1e-9)
			end
			-- 3rd first, 1st last (D2)
			t.expect(Top3Stage.times(TOP3, 3, 0).Land).toBeLessThan(Top3Stage.times(TOP3, 2, 0).Land)
			t.expect(Top3Stage.times(TOP3, 2, 0).Land).toBeLessThan(Top3Stage.times(TOP3, 1, 0).Land)
		end)

		t.it("hides, then falls FallHeight studs, accelerating, then lands; reduced motion has no fall", function()
			local times = Top3Stage.times(TOP3, 3, 0.42)
			local height = TOP3.FallHeight
			t.expect((Top3Stage.fall(times.Fall - 0.01, times, height))).toBe("Hidden")
			local phase, top = Top3Stage.fall(times.Fall, times, height)
			t.expect(phase).toBe("Falling")
			t.expect(top).toBeCloseTo(height, 1e-6)
			local fallTime = times.Land - times.Fall
			local _, half = Top3Stage.fall(times.Fall + fallTime / 2, times, height)
			t.expect(half).toBeCloseTo(height * 0.75, 1e-6)
			t.expect(height - half).toBeLessThan(half) -- slower in the first half
			local landed, zero = Top3Stage.fall(times.Land, times, height)
			t.expect(landed).toBe("Landed")
			t.expect(zero).toBe(0)
			t.expect((Top3Stage.fall(times.Land - 0.01, times, height, true))).toBe("Hidden")
			t.expect((Top3Stage.fall(times.Land, times, height, true))).toBe("Landed")
		end)
	end)

	t.describe("the rank clips", function()
		local lengths = { None = 0, Victory = math.huge, Defeat = math.huge, Inspect = 3, Wave = 2.4, Cheer = 2.2 }
		local overlap = 0.38

		t.it("plays Cheer, hands over to Victory while Cheer still shows in full, and holds Victory", function()
			local start = 2.42
			local clip, elapsed, hold = Top3Stage.clipAt({ "Cheer", "Victory" }, start, start - 0.01, lengths, overlap)
			t.expect(clip).toBe("None")
			t.expect(hold).toBeNil() -- landed, not holding yet
			clip, elapsed = Top3Stage.clipAt({ "Cheer", "Victory" }, start, start + 0.5, lengths, overlap)
			t.expect(clip).toBe("Cheer")
			t.expect(elapsed).toBeCloseTo(0.5, 1e-9)
			clip = Top3Stage.clipAt({ "Cheer", "Victory" }, start, start + 2.2 - overlap - 0.01, lengths, overlap)
			t.expect(clip).toBe("Cheer")
			clip, elapsed, hold = Top3Stage.clipAt({ "Cheer", "Victory" }, start, start + 2.2 - overlap + 0.01, lengths, overlap)
			t.expect(clip).toBe("Victory")
			t.expect(elapsed).toBeCloseTo(0.01, 1e-6)
			t.expect(hold).toBeNil()
			clip, _, hold = Top3Stage.clipAt({ "Cheer", "Victory" }, start, 999, lengths, overlap)
			t.expect(clip).toBe("Victory")
			t.expect(hold).toBeNil()
		end)

		t.it("plays the inspect or a Wave its full length, then stands gun-ready from that moment", function()
			local start = 1.72
			local clip, elapsed = Top3Stage.clipAt({ "Inspect" }, start, start + 2.9, lengths, overlap)
			t.expect(clip).toBe("Inspect")
			t.expect(elapsed).toBeCloseTo(2.9, 1e-9)
			local hold: number?
			clip, elapsed, hold = Top3Stage.clipAt({ "Inspect" }, start, start + 3.1, lengths, overlap)
			t.expect(clip).toBe("None")
			t.expect(hold).toBeCloseTo(start + 3, 1e-9)
			clip = Top3Stage.clipAt({ "Wave" }, 1.02, 1.02 + 2.39, lengths, overlap)
			t.expect(clip).toBe("Wave")
			clip, _, hold = Top3Stage.clipAt({ "Wave" }, 1.02, 1.02 + 2.41, lengths, overlap)
			t.expect(clip).toBe("None")
			t.expect(hold).toBeCloseTo(1.02 + 2.4, 1e-9)
			-- an emote before the inspect ends in full first (no hand-over into an action)
			clip = Top3Stage.clipAt({ "Wave", "Inspect" }, 0, 2.39, lengths, overlap)
			t.expect(clip).toBe("Wave")
			clip, elapsed = Top3Stage.clipAt({ "Wave", "Inspect" }, 0, 2.5, lengths, overlap)
			t.expect(clip).toBe("Inspect")
			t.expect(elapsed).toBeCloseTo(0.1, 1e-9)
		end)

		t.it("skips names it cannot play and stands gun-ready with no clips", function()
			local clip, _, hold = Top3Stage.clipAt({ "Twirl", "Wave" }, 1, 1.5, lengths, overlap)
			t.expect(clip).toBe("Wave")
			clip, _, hold = Top3Stage.clipAt({}, 1, 1.5, lengths, overlap)
			t.expect(clip).toBe("None")
			t.expect(hold).toBeNil()
		end)

		t.it("sways from the hold, eased in, a phase per rank, within Sway degrees", function()
			t.expect(Top3Stage.sway(4, 2, 4, 1.5, 0.22, 0.6)).toBe(0)
			local limit = math.rad(1.5)
			for l = 5, 9, 0.37 do
				local yaw = Top3Stage.sway(l, 2, 4, 1.5, 0.22, 0.6)
				t.expect(yaw).toBeCloseTo(limit * math.sin(2 * math.pi * 0.22 * l + 2 * 1.7), 1e-9)
				t.expect(math.abs(yaw)).toBeLessThanOrEqual(limit + 1e-9)
			end
			t.expect(Top3Stage.sway(6, 2, 4, 1.5, 0.22, 0.6)).never.toBeCloseTo(Top3Stage.sway(6, 3, 4, 1.5, 0.22, 0.6), 1e-4)
		end)
	end)

	t.describe("the landing ink", function()
		local floor = Vector3.new(4, 1, -6)
		local times = Top3Stage.times(TOP3, 3, 0.42)

		local function run(from: number, to: number, spec: { [string]: any }?, reduced: boolean?): { Call }
			local now = from
			local effects, calls = recorder(function(): number
				return now
			end)
			local options: any = {
				Key = "spec:3",
				Floor = floor,
				Color = INK,
				Times = times,
				Height = TOP3.FallHeight,
				Scale = 1,
				Low = false,
				Tuning = TUNING,
			}
			for key, value in spec or {} do
				options[key] = value
			end
			local ink = Top3Stage.landingInk(effects, options)
			local frames = math.ceil((to - from) * 60)
			for frame = 0, frames do
				now = from + frame / 60
				ink.Step(now, reduced)
			end
			return calls
		end

		t.it("shows the marker from Marker to Land, trails the fall, lands once (splat, glob ring, ripple)", function()
			local calls = run(-0.2, 1.2)
			local fields = named(calls, "Field")
			t.expect(#fields).toBeGreaterThan(10)
			for _, call in fields do
				t.expect(call.At).toBeGreaterThanOrEqual(times.Marker - 1e-9)
				t.expect(call.At).toBeLessThan(times.Land)
				t.expect(call.Args[1]).toBe("spec:3:Marker")
				t.expect(call.Args[2]).toBeCloseTo(floor, 0.1)
				t.expect(call.Args[3]).toBe(TUNING.MarkerRadius)
				t.expect(call.Args[4]).toBe(INK)
				t.expect(call.Args[5]).toBe(TUNING.Field)
			end
			t.expect(fields[1].At).toBeCloseTo(times.Marker, 1 / 60 + 1e-6)
			local pulses = named(calls, "Spray", "JumpRipple")
			t.expect(#pulses).toBeGreaterThanOrEqual(2)
			for index = 2, #pulses - 1 do -- (the last ripple is the landing's)
				t.expect(pulses[index].At - pulses[index - 1].At).toBeGreaterThanOrEqual(TUNING.PulseEvery - 1e-6)
			end
			local carries = named(calls, "Carry")
			t.expect(#carries).toBeGreaterThan(10)
			local last = math.huge
			for _, call in carries do
				t.expect(call.At).toBeGreaterThanOrEqual(times.Fall - 1e-9)
				t.expect(call.At).toBeLessThan(times.Land)
				t.expect(call.Args[1]).toBe("spec:3:Trail")
				t.expect(call.Args[4]).toBe(TUNING.Trail)
				local y = (call.Args[2] :: Vector3).Y
				t.expect(y).toBeLessThan(last) -- falling
				last = y
			end
			t.expect(#named(calls, "Drop")).toBe(1)
			local splats = named(calls, "Splat")
			t.expect(#splats).toBe(1)
			t.expect(splats[1].At).toBeGreaterThanOrEqual(times.Land)
			t.expect(splats[1].At).toBeLessThan(times.Land + 1 / 60 + 1e-6)
			t.expect(splats[1].Args[4]).toBe(TUNING.LandSize)
			t.expect(#named(calls, "Ring")).toBe(1)
			-- teardrops every DropsEvery studs fallen (at most one a frame), goo every GooEvery: 14 and 4 at 60 fps
			local drops = #named(calls, "Spray", "JumpTrail")
			t.expect(drops).toBeGreaterThanOrEqual(10)
			t.expect(drops).toBeLessThanOrEqual(#carries)
			t.expect(#named(calls, "Drip")).toBeGreaterThanOrEqual(3)
		end)

		t.it("scales the 1st's landing; low quality: a smaller splat, no glob ring, ripples or goo", function()
			local big = named(run(-0.2, 1.2, { Scale = 1.35 }), "Splat")
			t.expect(big[1].Args[4]).toBeCloseTo(TUNING.LandSize * 1.35, 1e-9)
			local calls = run(-0.2, 1.2, { Low = true })
			t.expect(#named(calls, "Ring")).toBe(0)
			t.expect(#named(calls, "Spray", "JumpRipple")).toBe(0)
			t.expect(#named(calls, "Drip")).toBe(0)
			t.expect(#named(calls, "Field")).toBeGreaterThan(10)
			t.expect(#named(calls, "Carry")).toBeGreaterThan(10)
			t.expect(named(calls, "Splat")[1].Args[4]).toBe(TUNING.LowLandSize)
		end)

		t.it("skips what a late first Step missed; reduced motion has no trail; Stop drops a trail in the air", function()
			local late = run(times.Land + 0.5, times.Land + 1)
			t.expect(#late).toBe(0)
			local reduced = run(-0.2, 1.2, nil, true)
			t.expect(#named(reduced, "Carry")).toBe(0)
			t.expect(#named(reduced, "Splat")).toBe(1)
			local now = times.Fall + 0.1
			local effects, calls = recorder(function(): number
				return now
			end)
			local ink = Top3Stage.landingInk(effects, {
				Key = "spec:stop",
				Floor = floor,
				Color = INK,
				Times = times,
				Height = TOP3.FallHeight,
				Scale = 1,
				Tuning = TUNING,
			})
			ink.Step(now)
			t.expect(#named(calls, "Carry")).toBe(1)
			ink.Stop()
			ink.Stop()
			t.expect(#named(calls, "Drop")).toBe(1)
		end)
	end)

	t.describe("Shared.Maps.Top3Spots", function()
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		local maps = if shared ~= nil then shared:FindFirstChild("Maps") else nil
		local module = if maps ~= nil then maps:FindFirstChild("Top3Spots") else nil
		local case = if module ~= nil and module:IsA("ModuleScript") then t.it else t.skip
		case("agrees on spot space, the end camera and the formation (once t3-spots' module is in)", function()
			local Top3Spots: any = require(module :: ModuleScript)
			local spot = spotAt(Vector3.new(-12, 5, 30), Vector3.new(0.3, 0, -1).Unit)
			local f, right = Top3Stage.axes(spot)
			local theirF, theirRight = Top3Spots.axes(spot)
			t.expect(theirF).toBeCloseTo(f, 1e-5)
			t.expect(theirRight).toBeCloseTo(right, 1e-5)
			t.expect(Top3Spots.toWorld(spot, 2, 1, -3)).toBeCloseTo(Top3Stage.toWorld(spot, 2, 1, -3), 1e-4)
			local theirs: CFrame = Top3Spots.camera(spot, CAMERA)
			local ours = Top3Stage.endCamera(spot, CAMERA)
			t.expect(theirs.Position).toBeCloseTo(ours.Position, 1e-3)
			t.expect(theirs.LookVector).toBeCloseTo(ours.LookVector, 1e-4)
			local stand = Top3Spots.stand(spot, 3, TOP3.SecondSide)
			for rank, point in Top3Stage.formation(TOP3.Formation, 3, TOP3.SecondSide, CAMERA.Side) do
				t.expect(stand[rank]).toBeCloseTo(Top3Stage.toWorld(spot, point.X, 0, point.Y), 1e-3)
			end
		end)
	end)
end
