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
	  * (Koi Crate, helper KA, 2026-10-12; build/KOI_CONTRACT.md) spacing from CrateMath.footprint: Default crates keep
	    MinGap / MinOpener / Footprint exactly; Koi crates use CrateMath.layout(count, "KoiCrate"), stay at least
	    footprint + GapMargin apart (open floor, edge, pillar, the real plate) and check the wider Koi box.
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
local function fakeWorld(floor: (x: number, z: number) -> number?, blocked: ((p: Vector3, box: Vector3?) -> boolean)?, inside: ((p: Vector3) -> boolean)?): World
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

-- gap / opener: the spacing to hold (default the Default crates' MinGap / MinOpener).
local function checkGaps(t: TestKit.Context, positions: { Vector3 }, origin: Vector3, gap: number?, opener: number?)
	local minGap = gap or CratePlacement.MinGap
	local minOpener = opener or CratePlacement.MinOpener
	for i, a in positions do
		t.expect(flat(a, origin) >= minOpener - 1e-6).toBe(true)
		for j, b in positions do
			if i < j and flat(a, b) < minGap - 1e-6 then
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

	t.describe("Koi Crate spacing (CrateMath.footprint)", function()
		local KOI = "KoiCrate"

		t.it("Default crates keep MinGap 3.5 (two or more), MinOpener 3.5 and the Footprint box, and place as before", function()
			t.expect(CratePlacement.MinGap).toBe(3.5)
			t.expect(CratePlacement.MinOpener).toBe(3.5)
			local ids = { "StreetPaint", "NeonArcade", "CosmicVault" }
			for index = 0, #ids do
				local crateId: string? = if index == 0 then nil else ids[index] -- nil = no crate id at all
				t.expect(CrateMath.styleOf(crateId)).toBe("Default")
				for count = 1, 10 do
					if count >= 2 then -- one crate has no pair to keep apart
						t.expect(CratePlacement.minGap(crateId, count)).toBe(3.5)
					end
					t.expect(CratePlacement.minOpener(crateId, count)).toBe(3.5)
					t.expect(CratePlacement.boxOf(crateId, count)).toBe(CratePlacement.Footprint)
				end
			end
			-- the same spots with or without a Default crate id, also when a pillar pulls them in
			local origin = Vector3.new(0, 0, 0)
			local pillar = CratePlacement.toWorld(origin, 0, CrateMath.layout(5)[3])
			local world = fakeWorld(function(_x, _z)
				return 0
			end, function(p: Vector3): boolean
				return flat(p, pillar) < 4.5
			end)
			for _, count in { 1, 5, 10 } do
				local plain = CratePlacement.place(origin, 0, count, world)
				local named = CratePlacement.place(origin, 0, count, world, "CosmicVault")
				t.expect(named).toEqual(plain)
			end
		end)

		t.it("Koi: at least footprint + GapMargin apart, the opener clear of the crate's side, a box wider than the crate", function()
			t.expect(CrateMath.styleOf(KOI)).toBe("Koi")
			for count = 1, 10 do
				local across = CrateMath.footprint(KOI, count)
				t.expect(across > 3.4).toBe(true)
				t.expect(CratePlacement.minGap(KOI, count)).toBeCloseTo(math.max(3.5, across + CratePlacement.GapMargin), 1e-9)
				t.expect(CratePlacement.minGap(KOI, count) >= across).toBe(true)
				t.expect(CratePlacement.minOpener(KOI, count) >= across / 2 + CratePlacement.OpenerRoom - 1e-9).toBe(true)
				local box = CratePlacement.boxOf(KOI, count)
				t.expect(box.X >= across + CratePlacement.BoxMargin - 1e-6 and box.Z >= across + CratePlacement.BoxMargin - 1e-6).toBe(true)
				t.expect(box.Y).toBe(CratePlacement.Footprint.Y)
			end
		end)

		t.it("an open floor keeps every Koi slot where CrateMath.layout(count, KoiCrate) puts it (1..10 crates)", function()
			local origin = Vector3.new(100, 20, 50)
			local yaw = 0.7
			local world = fakeWorld(function(_x, _z)
				return 20
			end)
			for count = 1, 10 do
				local positions, moved = CratePlacement.place(origin, yaw, count, world, KOI)
				local layout = CrateMath.layout(count, KOI)
				t.expect(#positions).toBe(count)
				for slot, offset in layout do
					t.expect(near(positions[slot], CratePlacement.toWorld(origin, yaw, offset))).toBe(true)
					t.expect(moved[slot]).toBe(false)
				end
				checkGaps(t, positions, origin, CratePlacement.minGap(KOI, count), CratePlacement.minOpener(KOI, count))
			end
		end)

		t.it("Koi slots pulled in by the plate's edge or a pillar stay footprint apart; the world gets the Koi box", function()
			local origin = Vector3.new(0, 0, 0)
			local edge = fakeWorld(function(_x, _z)
				return 0
			end, nil, function(p: Vector3): boolean
				return flat(p, origin) <= 11 -- the Koi group arc is 12.15 studs out
			end)
			for _, count in { 2, 4 } do
				local positions, moved = CratePlacement.place(origin, 0.3, count, edge, KOI)
				for slot, p in positions do
					t.expect(flat(p, origin) <= 11).toBe(true)
					t.expect(moved[slot]).toBe(true)
				end
				checkGaps(t, positions, origin, CratePlacement.minGap(KOI, count), CratePlacement.minOpener(KOI, count))
			end
			local pillar = CratePlacement.toWorld(origin, 0, CrateMath.layout(5, KOI)[3])
			local boxes: { Vector3 } = {}
			local blocked = fakeWorld(function(_x, _z)
				return 0
			end, function(p: Vector3, box: Vector3?): boolean
				table.insert(boxes, box or Vector3.zero)
				return flat(p, pillar) < 6
			end)
			local positions = CratePlacement.place(origin, 0, 5, blocked, KOI)
			for _, p in positions do
				t.expect(flat(p, pillar) >= 6).toBe(true)
			end
			checkGaps(t, positions, origin, CratePlacement.minGap(KOI, 5), CratePlacement.minOpener(KOI, 5))
			t.expect(#boxes > 0).toBe(true)
			for _, box in boxes do
				t.expect(box).toBe(CratePlacement.boxOf(KOI, 5))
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

		-- crateId (Koi): the crate's own layout, gaps and box
		local function check(t2: TestKit.Context, plate: Model, config: any, spot: Vector3, yaw: number, count: number, sameLevel: boolean, crateId: string?)
			local world = CratePlacement.plateWorld(plate, { WalkersName = config.WalkersName, Center = config.Origin, Radius = config.Radius })
			local origin = CratePlacement.feet(spot + Vector3.new(0, 3, 0), world, 3)
			t2.expect(math.abs(origin.Y - spot.Y) < 0.05).toBe(true)
			local positions = CratePlacement.place(origin, yaw, count, world, crateId)
			local box = if crateId ~= nil then CratePlacement.boxOf(crateId, count) else nil
			t2.expect(#positions).toBe(count)
			for slot, p in positions do
				if sameLevel and math.abs(p.Y - origin.Y) > CratePlacement.MaxStep then
					t2.fail(string.format("slot %d at height %.2f, the opener at %.2f", slot, p.Y - config.Origin.Y, origin.Y - config.Origin.Y))
				end
				local floor = world.Floor(p.X, p.Z, p.Y + 0.5)
				if floor == nil or math.abs(floor - p.Y) > 0.05 then
					t2.fail(string.format("slot %d at %s is not on a floor", slot, tostring(p - config.Origin)))
				end
				if world.Blocked(p, box) then
					t2.fail(string.format("slot %d overlaps a solid part at %s", slot, tostring(p - config.Origin)))
				end
				if flat(p, config.Origin) > config.Radius - 3 then
					t2.fail(string.format("slot %d is %.1f studs from the centre", slot, flat(p, config.Origin)))
				end
			end
			if crateId ~= nil then
				checkGaps(t2, positions, origin, CratePlacement.minGap(crateId, count), CratePlacement.minOpener(crateId, count))
			else
				checkGaps(t2, positions, origin)
			end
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

		t.it("(Koi) keeps 1, 2, 4 and 10 Koi crates footprint apart on the same spots, clear of solid parts with the Koi box", function()
			withPlate(function(plate: Model, config: any)
				local o = config.Origin
				local cases = {
					{ o, 0 },
					{ o + Vector3.new(0, 0, -24), 0 },
					{ o + Vector3.new(18, 0, -2), math.rad(-90) },
					{ o + Vector3.new(-17, 0, 0), math.rad(90) },
					{ o + Vector3.new(0, 0, 38), math.pi },
				}
				for _, case in cases do
					for _, count in { 1, 2, 4, 10 } do
						check(t, plate, config, case[1], case[2], count, true, "KoiCrate")
					end
				end
				local ledge = o + Vector3.new(-27, 5, -6)
				check(t, plate, config, ledge, 0, 1, true, "KoiCrate")
				check(t, plate, config, ledge, 0, 10, false, "KoiCrate")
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
