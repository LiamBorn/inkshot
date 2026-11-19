--!strict
--[[
	Admin dashboard 2026-10-14 (movement helper; PLAN §5.2 N13): the spectate power's camera
	(CameraController.AdminSpectate), its pure parts:
	  * parseUserId: the AdminSpectate attribute (a UserId string) -> a whole non-zero id, never yourself;
	  * findTarget: the player's character must be a Model in the Workspace with a BasePart HumanoidRootPart;
	  * track: retries a missing character once per RetrySeconds (the lobby), picks a respawned character up at once,
	    holds a lost one for HoldSeconds, then gives the camera back (Idle); a new id starts over;
	  * the orbit: starts behind the target, pitch / distance clamped, the lens pulled in front of walls.
	Deterministic (a fake clock and a fake player lookup; real Models in a temporary Workspace folder far from the map).
]]

local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local CameraFolder = StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController
local AdminSpectate = require(CameraFolder.AdminSpectate)

local T = AdminSpectate.Tuning

local function near(a: Vector3, b: Vector3, epsilon: number?): boolean
	return (a - b).Magnitude <= (epsilon or 1e-3)
end

return function(t: TestKit.Context)
	local holder: Folder? = nil

	local function folder(): Folder
		local current = holder
		if current ~= nil then
			return current
		end
		local created = Instance.new("Folder")
		created.Name = "AdminSpectateSpec"
		created.Archivable = false
		created.Parent = Workspace
		holder = created
		return created
	end

	-- A character Model with a root part at `position` (parented to the spec folder unless `parent` is false).
	local function character(position: Vector3, parent: boolean?): (Model, BasePart)
		local model = Instance.new("Model")
		model.Name = "SpectateTarget"
		local root = Instance.new("Part")
		root.Name = T.RootName
		root.Anchored = true
		root.CanCollide = false
		root.CFrame = CFrame.new(position)
		root.Parent = model
		model.PrimaryPart = root
		if parent ~= false then
			model.Parent = folder()
		end
		return model, root
	end

	t.afterEach(function()
		local current = holder
		holder = nil
		if current ~= nil then
			current:Destroy()
		end
	end)

	t.describe("parseUserId", function()
		t.it("reads the attribute's UserId string (or a number), never yourself", function()
			t.expect(AdminSpectate.parseUserId("123", 5)).toBe(123)
			t.expect(AdminSpectate.parseUserId("  42 ", nil)).toBe(42)
			t.expect(AdminSpectate.parseUserId(77, 5)).toBe(77)
			t.expect(AdminSpectate.parseUserId("-1", 5)).toBe(-1) -- Studio's test players
			t.expect(AdminSpectate.parseUserId("5", 5)).toBeNil()
			t.expect(AdminSpectate.parseUserId(5, 5)).toBeNil()
			for _, bad in { "", "0", "abc", "12.5", "1e3", " ", "12 34", 12.5, 0, math.huge, 0 / 0, true, Vector3.zero } do
				t.expect(AdminSpectate.parseUserId(bad, 5)).toBeNil()
			end
			t.expect(AdminSpectate.parseUserId(nil, 5)).toBeNil()
		end)
	end)

	t.describe("findTarget", function()
		t.it("needs a player whose character is a Model in the Workspace with a BasePart root", function()
			local fake: { Character: any } = { Character = nil }
			local function lookup(id: number): any
				return if id == 9 then fake else nil
			end
			t.expect(AdminSpectate.findTarget(nil, lookup)).toBeNil()
			t.expect(AdminSpectate.findTarget(8, lookup)).toBeNil() -- not in the game
			t.expect(AdminSpectate.findTarget(9, lookup)).toBeNil() -- no character (the lobby)

			local away = character(Vector3.new(9000, 9000, 9000), false)
			fake.Character = away
			t.expect(AdminSpectate.findTarget(9, lookup)).toBeNil() -- not in the world

			local model, root = character(Vector3.new(9000, 9000, 9000))
			fake.Character = model
			local found, foundModel = AdminSpectate.findTarget(9, lookup)
			t.expect(found).toBe(root)
			t.expect(foundModel).toBe(model)

			root.Name = "Torso"
			t.expect(AdminSpectate.findTarget(9, lookup)).toBeNil() -- no root
			local notAPart = Instance.new("Folder")
			notAPart.Name = T.RootName
			notAPart.Parent = model
			t.expect(AdminSpectate.findTarget(9, lookup)).toBeNil()
			away:Destroy()
		end)
	end)

	t.describe("track", function()
		t.it("is idle without an id, and retries a missing character once per RetrySeconds", function()
			local fake: { Character: any } = { Character = nil }
			local function lookup(id: number): any
				return if id == 9 then fake else nil
			end
			local track = AdminSpectate.newTrack()
			t.expect(AdminSpectate.track(track, 0, nil, lookup)).toBe("Idle")
			t.expect(track.Lookups).toBe(0)
			for _, now in { 0, 0.3, T.RetrySeconds * 0.99 } do
				t.expect(AdminSpectate.track(track, now, 9, lookup)).toBe("Idle")
			end
			t.expect(track.Lookups).toBe(1)
			local model, root = character(Vector3.new(9000, 9000, 9000))
			fake.Character = model
			t.expect(AdminSpectate.track(track, T.RetrySeconds * 0.995, 9, lookup)).toBe("Idle") -- not looked yet
			local mode, found = AdminSpectate.track(track, T.RetrySeconds, 9, lookup)
			t.expect(mode).toBe("Follow")
			t.expect(found).toBe(root)
			t.expect(track.Lookups).toBe(2)
			-- following costs no lookups
			for i = 1, 5 do
				t.expect(AdminSpectate.track(track, T.RetrySeconds + i, 9, lookup)).toBe("Follow")
			end
			t.expect(track.Lookups).toBe(2)
		end)

		t.it("picks a respawned character up at once, holds a lost one, then gives the camera back", function()
			local fake: { Character: any } = { Character = nil }
			local present = true
			local function lookup(id: number): any
				return if id == 9 and present then fake else nil
			end
			local first, firstRoot = character(Vector3.new(9000, 9000, 9000))
			fake.Character = first
			local track = AdminSpectate.newTrack()
			local _, found = AdminSpectate.track(track, 10, 9, lookup)
			t.expect(found).toBe(firstRoot)

			-- respawn: a new character replaces the old one (the old body may still be in the world)
			local second, secondRoot = character(Vector3.new(9050, 9000, 9000))
			fake.Character = second
			local mode, again = AdminSpectate.track(track, 10.1, 9, lookup)
			t.expect(mode).toBe("Follow")
			t.expect(again).toBe(secondRoot)

			-- splatted: no character for a while
			fake.Character = nil
			t.expect(AdminSpectate.track(track, 11, 9, lookup)).toBe("Hold")
			t.expect(AdminSpectate.track(track, 11 + T.HoldSeconds * 0.9, 9, lookup)).toBe("Hold")
			t.expect(AdminSpectate.track(track, 11 + T.HoldSeconds + 0.01, 9, lookup)).toBe("Idle")
			-- back with a character
			local third, thirdRoot = character(Vector3.new(9100, 9000, 9000))
			fake.Character = third
			local back, root = AdminSpectate.track(track, 11 + T.HoldSeconds + T.RetrySeconds + 0.02, 9, lookup)
			t.expect(back).toBe("Follow")
			t.expect(root).toBe(thirdRoot)

			-- a removed root or a character taken out of the world counts as lost too
			thirdRoot.Parent = nil
			t.expect(AdminSpectate.track(track, 30, 9, lookup)).toBe("Hold")
			thirdRoot.Parent = third
			t.expect(AdminSpectate.track(track, 30.5, 9, lookup)).toBe("Hold") -- the next lookup is at 31
			t.expect(AdminSpectate.track(track, 31, 9, lookup)).toBe("Follow")
			third.Parent = nil
			t.expect(AdminSpectate.track(track, 31.1, 9, lookup)).toBe("Hold")

			-- the player left the game
			third.Parent = folder()
			t.expect(AdminSpectate.track(track, 33, 9, lookup)).toBe("Follow")
			present = false
			t.expect(AdminSpectate.track(track, 33.1, 9, lookup)).toBe("Hold")
			t.expect(AdminSpectate.track(track, 33.1 + T.HoldSeconds + 0.01, 9, lookup)).toBe("Idle")
			first:Destroy()
			second:Destroy()
		end)

		t.it("starts over for a different id (no hold carried over)", function()
			local fake: { Character: any } = { Character = nil }
			local function lookup(id: number): any
				return if id == 9 then fake else nil
			end
			local model = character(Vector3.new(9000, 9000, 9000))
			fake.Character = model
			local track = AdminSpectate.newTrack()
			t.expect(AdminSpectate.track(track, 0, 9, lookup)).toBe("Follow")
			fake.Character = nil
			t.expect(AdminSpectate.track(track, 0.1, 9, lookup)).toBe("Hold")
			t.expect(AdminSpectate.track(track, 0.2, 12, lookup)).toBe("Idle") -- someone else, no character
			t.expect(track.UserId).toBe(12)
			t.expect(track.LostAt).toBeNil()
			t.expect(AdminSpectate.track(track, 0.3, nil, lookup)).toBe("Idle")
			t.expect(track.UserId).toBeNil()
		end)
	end)

	t.describe("orbit", function()
		t.it("starts behind the target, looking at the focus from the orbit distance", function()
			local orbit = AdminSpectate.newOrbit()
			orbit.Yaw = AdminSpectate.yawBehind(Vector3.new(0, 0, -1)) -- target faces -Z
			local focus = Vector3.new(10, 5, 10)
			local pose = AdminSpectate.poseAt(focus, orbit)
			t.expect((pose.Position - focus).Magnitude).toBeCloseTo(T.Distance, 1e-3)
			t.expect(pose.Position.Z).toBeGreaterThan(focus.Z) -- behind a target facing -Z
			t.expect(pose.Position.Y).toBeGreaterThan(focus.Y) -- above it (Pitch < 0)
			t.expect(near(pose.LookVector, (focus - pose.Position).Unit)).toBe(true)
			-- facing +X: the camera sits on -X
			orbit.Yaw = AdminSpectate.yawBehind(Vector3.new(1, 0, 0))
			t.expect(AdminSpectate.poseAt(focus, orbit).Position.X).toBeLessThan(focus.X)
			-- a shorter (collision) distance
			t.expect((AdminSpectate.poseAt(focus, orbit, 3).Position - focus).Magnitude).toBeCloseTo(3, 1e-3)
		end)

		t.it("turns right / up, clamps the pitch and the zoom, and ignores bad input", function()
			local orbit = AdminSpectate.newOrbit()
			local focus = Vector3.zero
			local before = AdminSpectate.poseAt(focus, orbit).Position
			AdminSpectate.turn(orbit, 0.3, 0)
			local after = AdminSpectate.poseAt(focus, orbit)
			-- a turn to the right: the new view direction lies to the right of the old one (seen from above)
			t.expect(after.LookVector:Cross(AdminSpectate.poseAt(focus, AdminSpectate.newOrbit()).LookVector).Y).toBeGreaterThan(0)
			t.expect(near(after.Position, before)).toBe(false)
			AdminSpectate.turn(orbit, 0, 10)
			t.expect(orbit.Pitch).toBeCloseTo(math.rad(T.MaxPitch), 1e-9)
			AdminSpectate.turn(orbit, 0, -10)
			t.expect(orbit.Pitch).toBeCloseTo(math.rad(T.MinPitch), 1e-9)
			AdminSpectate.turn(orbit, 0, 0, 1000)
			t.expect(orbit.Distance).toBe(T.MinDistance)
			AdminSpectate.turn(orbit, 0, 0, -1000)
			t.expect(orbit.Distance).toBe(T.MaxDistance)
			local yaw, pitch, distance = orbit.Yaw, orbit.Pitch, orbit.Distance
			AdminSpectate.turn(orbit, 0 / 0, 0 / 0, 0 / 0)
			AdminSpectate.turn(orbit, math.huge, -math.huge, math.huge)
			t.expect(orbit.Yaw).toBe(yaw)
			t.expect(orbit.Pitch).toBe(pitch)
			t.expect(orbit.Distance).toBe(distance)
		end)

		t.it("pulls the lens in front of a wall between the focus and the camera", function()
			local orbit = AdminSpectate.newOrbit()
			local focus = Vector3.zero
			t.expect(AdminSpectate.clearDistance(focus, orbit, nil)).toBe(orbit.Distance)
			t.expect(AdminSpectate.clearDistance(focus, orbit, function()
				return nil
			end)).toBe(orbit.Distance)
			t.expect(AdminSpectate.clearDistance(focus, orbit, function()
				return 5
			end)).toBeCloseTo(5 - T.CollisionMargin, 1e-9)
			t.expect(AdminSpectate.clearDistance(focus, orbit, function()
				return 0.1
			end)).toBe(T.MinCollisionDistance)
			-- the probe runs from the focus toward the camera
			local seen: Vector3? = nil
			AdminSpectate.clearDistance(focus, orbit, function(_origin: Vector3, direction: Vector3)
				seen = direction
				return nil
			end)
			local camera = AdminSpectate.poseAt(focus, orbit).Position
			t.expect(seen).never.toBeNil()
			t.expect(near((seen :: Vector3).Unit, camera.Unit)).toBe(true)
		end)
	end)

	-- (live check 2026-10-14) a free mouse reports no Delta: the drag is measured from the cursor
	t.describe("dragDelta", function()
		t.it("measures a free-mouse drag from the cursor (zero for its first sample)", function()
			local first = AdminSpectate.dragDelta(nil, Vector2.new(900, 360))
			t.expect(first.X).toBe(0)
			t.expect(first.Y).toBe(0)
			local moved = AdminSpectate.dragDelta(Vector2.new(900, 360), Vector2.new(960, 380))
			t.expect(moved.X).toBe(60)
			t.expect(moved.Y).toBe(20)
			local orbit = AdminSpectate.newOrbit()
			local k = AdminSpectate.Tuning.MouseRadiansPerPixel
			local drag = AdminSpectate.dragDelta(Vector2.new(900, 360), Vector2.new(1080, 360))
			AdminSpectate.turn(orbit, drag.X * k, -drag.Y * k)
			t.expect(math.abs(orbit.Yaw - (2 * math.pi - 180 * k)) < 1e-9).toBe(true)
		end)
	end)

	t.describe("start", function()
		t.it("does nothing outside a client (Edit mode, the server)", function()
			local stop = AdminSpectate.start({})
			t.expect(type(stop)).toBe("function")
			stop()
			t.expect(AdminSpectate.inspect()).toBeNil()
		end)
	end)
end
