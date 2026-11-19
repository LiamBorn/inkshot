--!strict
--[[
	Crates/CratePlacement (skin crates build, helper B, 2026-10-12; build/CONTRACT.md §3 Origin / Yaw / Pos, §4 Open
	step 3): CrateService/CratePlacement.
	  * frame: Yaw <-> look vector as CFrame.fromOrientation(0, Yaw, 0), layout X = right, Z = forward;
	  * fake worlds: an open floor keeps the layout; a missing floor, a ledge, a blocker or the plate's edge pulls the
	    slot toward the opener; crates keep their gap; nothing fits = the most pulled spot;
	  * the real plate (LobbyPlateService.PlateBuilder, built far away in a non-Archivable model and destroyed after):
	    from spots next to the pillars, the stair, the ledge and the edge, every crate lands on the opener's floor
	    level, overlaps nothing solid and stays on the plate.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local CrateMath = require(ReplicatedStorage.Shared.Crates.CrateMath)
local LobbyPlateConfig = require(ReplicatedStorage.Shared.Config.LobbyPlateConfig)
local CratePlacement = require(ServerScriptService.Server.Services.CrateService.CratePlacement)
local PlateBuilder = require(ServerScriptService.Server.Services.LobbyPlateService.PlateBuilder)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

type World = CratePlacement.World

local function near(a: Vector3, b: Vector3, eps: number?): boolean
	return (a - b).Magnitude <= (eps or 1e-3)
end

local function flat(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- A world from a floor-height function (nil = no floor) and an optional blocked test.
local function fakeWorld(floor: (x: number, z: number) -> number?, blocked: ((p: Vector3) -> boolean)?, inside: ((p: Vector3) -> boolean)?): World
	return {
		Floor = function(x: number, z: number, _top: number): number?
			return floor(x, z)
		end,
		Blocked = blocked or function(_p: Vector3): boolean
			return false
		end,
		Inside = inside or function(_p: Vector3): boolean
			return true
		end,
	}
end

local function checkGaps(t: TestKit.Context, positions: { Vector3 }, origin: Vector3)
	for i, a in positions do
		t.expect(flat(a, origin) >= CratePlacement.MinOpener - 1e-6).toBe(true)
		for j, b in positions do
			if i < j and flat(a, b) < CratePlacement.MinGap - 1e-6 then
				t.fail(string.format("slots %d and %d are %.2f studs apart", i, j, flat(a, b)))
			end
		end
	end
end

return function(t: TestKit.Context)
	t.describe("frame", function()
		t.it("yawOf inverts CFrame.fromOrientation(0, Yaw, 0).LookVector", function()
			for _, yaw in { 0, 0.5, -1.2, math.pi / 2, 3 } do
				local look = CFrame.fromOrientation(0, yaw, 0).LookVector
				local back = CratePlacement.yawOf(look)
				t.expect(near(CFrame.fromOrientation(0, back, 0).LookVector, look)).toBe(true)
			end
			t.expect(CratePlacement.yawOf(Vector3.new(0, 1, 0))).toBe(0)
			t.expect(CratePlacement.yawOf(Vector3.new(0, 0.2, -3))).toBeCloseTo(0, 1e-6)
		end)

		t.it("layout X is the opener's right and Z their forward", function()
			local origin = Vector3.new(10, 5, -3)
			local yaw = math.rad(90) -- facing -X
			local right, forward = CratePlacement.axes(yaw)
			t.expect(near(forward, Vector3.new(-1, 0, 0))).toBe(true)
			t.expect(near(right, Vector3.new(0, 0, -1))).toBe(true)
			t.expect(near(CratePlacement.toWorld(origin, yaw, Vector3.new(2, 0, 4)), origin + Vector3.new(-4, 0, -2))).toBe(true)
		end)

		t.it("feet: the floor under the root, else root minus the drop", function()
			local world = fakeWorld(function(_x, _z)
				return 2
			end)
			t.expect(near(CratePlacement.feet(Vector3.new(1, 9, 1), world, 3), Vector3.new(1, 2, 1))).toBe(true)
			local none = fakeWorld(function(_x, _z)
				return nil
			end)
			t.expect(near(CratePlacement.feet(Vector3.new(1, 9, 1), none, 3), Vector3.new(1, 6, 1))).toBe(true)
		end)
	end)

	t.describe("fake worlds", function()
		t.it("an open floor keeps every slot where CrateMath.layout puts it (1..10 crates)", function()
			local origin = Vector3.new(100, 20, 50)
			local yaw = 0.7
			local world = fakeWorld(function(_x, _z)
				return 20
			end)
			for count = 1, 10 do
				local positions, moved = CratePlacement.place(origin, yaw, count, world)
				local layout = CrateMath.layout(count)
				t.expect(#positions).toBe(count)
				for slot, offset in layout do
					t.expect(near(positions[slot], CratePlacement.toWorld(origin, yaw, offset))).toBe(true)
					t.expect(moved[slot]).toBe(false)
				end
			end
		end)

		t.it("a missing floor pulls the slot toward the opener (same direction)", function()
			local origin = Vector3.new(0, 0, 0)
			-- floor only within 7 studs of the opener: the single slot (9.5 studs out) is pulled to 0.7 of the way
			local world = fakeWorld(function(x, z)
				return if math.sqrt(x * x + z * z) <= 7 then 0 else nil
			end)
			local positions, moved = CratePlacement.place(origin, 0, 1, world)
			local want = CratePlacement.toWorld(origin, 0, CrateMath.layout(1)[1] * 0.7)
			t.expect(near(positions[1], want)).toBe(true)
			t.expect(moved[1]).toBe(true)
		end)

		t.it("a ledge or stair (floor more than MaxStep off) is avoided; a small step is fine", function()
			local origin = Vector3.new(0, 10, 0)
			local function world(high: number): World
				return fakeWorld(function(x, z)
					return if math.sqrt(x * x + z * z) > 7.5 then 10 + high else 10
				end)
			end
			local up = CratePlacement.place(origin, 0, 1, world(2.5))
			t.expect(flat(up[1], origin) <= 7.5).toBe(true)
			t.expect(up[1].Y).toBe(10)
			local down = CratePlacement.place(origin, 0, 1, world(-4))
			t.expect(flat(down[1], origin) <= 7.5).toBe(true)
			local small = CratePlacement.place(origin, 0, 1, world(1))
			t.expect(flat(small[1], origin)).toBeCloseTo(CrateMath.SingleRadius, 1e-3)
			t.expect(small[1].Y).toBe(11)
		end)

		t.it("a blocker (pillar) is avoided and every crate keeps its gap", function()
			local origin = Vector3.new(0, 0, 0)
			local yaw = 0
			local pillar = CratePlacement.toWorld(origin, yaw, CrateMath.layout(5)[3])
			local world = fakeWorld(function(_x, _z)
				return 0
			end, function(p: Vector3): boolean
				return flat(p, pillar) < 4.5
			end)
			local positions = CratePlacement.place(origin, yaw, 5, world)
			for _, p in positions do
				t.expect(flat(p, pillar) >= 4.5).toBe(true)
			end
			checkGaps(t, positions, origin)
		end)

		t.it("the plate's edge (Inside) pulls slots in, keeping the gaps", function()
			local origin = Vector3.new(0, 0, 0)
			local world = fakeWorld(function(_x, _z)
				return 0
			end, nil, function(p: Vector3): boolean
				return flat(p, origin) <= 8 -- a small disc around the opener: every layout slot is outside
			end)
			for _, count in { 1, 4 } do
				local positions, moved = CratePlacement.place(origin, 0.3, count, world)
				for slot, p in positions do
					t.expect(flat(p, origin) <= 8).toBe(true)
					t.expect(moved[slot]).toBe(true)
				end
				checkGaps(t, positions, origin)
			end
		end)

		t.it("nothing fits: the most pulled spot at the opener's floor height", function()
			local origin = Vector3.new(4, 3, 4)
			local world = fakeWorld(function(_x, _z)
				return nil
			end)
			local positions, moved = CratePlacement.place(origin, 0, 2, world)
			local scale = CratePlacement.Scales[#CratePlacement.Scales]
			for slot, offset in CrateMath.layout(2) do
				t.expect(near(positions[slot], CratePlacement.toWorld(origin, 0, offset * scale))).toBe(true)
				t.expect(moved[slot]).toBe(true)
			end
		end)
	end)

	t.describe("the real plate", function()
		local function withPlate(body: (plate: Model, config: any) -> ())
			local config = table.clone(LobbyPlateConfig) :: any
			config.Origin = Vector3.new(-6000, 1400, -6000)
			local holder = Instance.new("Model")
			holder.Name = "CratesPlacementSpec_B"
			holder.Archivable = false
			local plate = PlateBuilder.build(config)
			plate.Parent = holder
			local walkers = Instance.new("Folder")
			walkers.Name = config.WalkersName
			walkers.Parent = plate
			-- a fake walker root right where a crate would go: the rays must ignore it
			local root = Instance.new("Part")
			root.Name = "HumanoidRootPart"
			root.Anchored = true
			root.Size = Vector3.new(6, 6, 6)
			root.Position = config.Origin + Vector3.new(0, 3, -9)
			root.CanQuery = true
			root.Parent = walkers
			holder.Parent = Workspace
			local ok, problem = pcall(body, plate, config)
			holder:Destroy()
			if not ok then
				error(problem, 0)
			end
		end

		local function check(t2: TestKit.Context, plate: Model, config: any, spot: Vector3, yaw: number, count: number, sameLevel: boolean)
			local world = CratePlacement.plateWorld(plate, { WalkersName = config.WalkersName, Center = config.Origin, Radius = config.Radius })
			local origin = CratePlacement.feet(spot + Vector3.new(0, 3, 0), world, 3)
			t2.expect(math.abs(origin.Y - spot.Y) < 0.05).toBe(true)
			local positions = CratePlacement.place(origin, yaw, count, world)
			t2.expect(#positions).toBe(count)
			for slot, p in positions do
				if sameLevel and math.abs(p.Y - origin.Y) > CratePlacement.MaxStep then
					t2.fail(string.format("slot %d at height %.2f, the opener at %.2f", slot, p.Y - config.Origin.Y, origin.Y - config.Origin.Y))
				end
				local floor = world.Floor(p.X, p.Z, p.Y + 0.5)
				if floor == nil or math.abs(floor - p.Y) > 0.05 then
					t2.fail(string.format("slot %d at %s is not on a floor", slot, tostring(p - config.Origin)))
				end
				if world.Blocked(p) then
					t2.fail(string.format("slot %d overlaps a solid part at %s", slot, tostring(p - config.Origin)))
				end
				if flat(p, config.Origin) > config.Radius - 3 then
					t2.fail(string.format("slot %d is %.1f studs from the centre", slot, flat(p, config.Origin)))
				end
			end
			checkGaps(t2, positions, origin)
		end

		t.it("keeps up to 10 crates on the opener's floor level by the spawn pad, pillars, stair, ramp and edge; off the ledge too", function()
			withPlate(function(plate: Model, config: any)
				local o = config.Origin
				local cases = {
					{ o, 0 }, -- spawn pad, facing the pillars
					{ o + Vector3.new(0, 0, -24), 0 }, -- just short of the pillars, facing them
					{ o + Vector3.new(18, 0, -2), math.rad(-90) }, -- facing the stair (+X)
					{ o + Vector3.new(-17, 0, 0), math.rad(90) }, -- facing the ledge / ramp (-X)
					{ o + Vector3.new(0, 0, 38), math.pi }, -- facing the edge (+Z)
				}
				for _, case in cases do
					for _, count in { 1, 4, 10 } do
						check(t, plate, config, case[1], case[2], count, true)
					end
				end
				-- on the ledge (9 x 10, 5 up): one crate stays up there; ten can't, so the rest land on the floor below
				local ledge = o + Vector3.new(-27, 5, -6)
				check(t, plate, config, ledge, 0, 1, true)
				check(t, plate, config, ledge, 0, 10, false)
			end)
		end)

		t.it("ignores the Walkers folder (a walker root in the way changes nothing)", function()
			withPlate(function(plate: Model, config: any)
				local world = CratePlacement.plateWorld(plate, { WalkersName = config.WalkersName, Center = config.Origin, Radius = config.Radius })
				t.expect(world.Floor(config.Origin.X, config.Origin.Z - 9, config.Origin.Y + 6)).toBeCloseTo(config.Origin.Y, 0.05)
				t.expect(world.Blocked(config.Origin + Vector3.new(0, 0, -9))).toBe(false)
				t.expect(world.Blocked(config.Origin + Vector3.new(13, 0, -35))).toBe(true) -- a pillar
			end)
		end)
	end)
end
