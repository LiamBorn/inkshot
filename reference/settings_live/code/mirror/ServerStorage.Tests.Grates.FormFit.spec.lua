--!strict
--[[
	FormFit (Chat 06B): room for the kid capsule when a squid turns back into a kid, against real
	Roblox geometry (temporary parts far from the arena, removed after every case):
	  * open floor: fits, no push;
	  * a wall closer than the kid's radius: fits after a horizontal push away from it, clear of it;
	  * low cover (a 2-stud block the squid ball touches): fits after a push;
	  * a ceiling 3 studs up (a low gap) or a corridor narrower than the kid: no room, nothing moved.
	Edit mode (the collision groups do not exist there, so the default group stands in for the kid's).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local FormFit = require(ReplicatedStorage.Shared.Movement.FormFit)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local BODY = PlayerConfig.Body
local FEET = CharacterRig.GetFeetOffset()
local BASE = Vector3.new(4000, 300, 4000) -- far from every map
local SKIN = BODY.FormFitSkin

local function block(parent: Instance, size: Vector3, centre: Vector3): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.Size = size
	part.CFrame = CFrame.new(centre)
	part.Parent = parent
	return part
end

type Fixture = { Folder: Folder, Model: Model, Root: BasePart, Fit: FormFit.Fit }

-- A squid-form bot rig standing at BASE on a floor; `build` adds geometry around it.
local function withFixture(build: (folder: Folder) -> (), body: (fixture: Fixture) -> ())
	local folder = Instance.new("Folder")
	folder.Name = "GrateSpecFixture"
	block(folder, Vector3.new(40, 1, 40), BASE - Vector3.new(0, 0.5, 0))
	build(folder)
	local model = CharacterRig.BuildBotCharacter("GrateSpecFitBot")
	local root = CharacterRig.ConfigureCharacter(model) :: BasePart
	root.Anchored = true
	model:PivotTo(CFrame.new(BASE + Vector3.new(0, FEET, 0)))
	model.Parent = folder
	folder.Parent = Workspace
	CharacterRig.SetColliderForm(root, "Squid")
	local fixture: Fixture = { Folder = folder, Model = model, Root = root, Fit = FormFit.new(model, root) }
	local ok, err = pcall(function(): string?
		body(fixture)
		return nil
	end)
	folder:Destroy()
	if not ok then
		error(err, 0)
	end
end

local function kidOverlaps(fixture: Fixture): boolean
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { fixture.Model }
	params.RespectCanCollide = true
	local pieces = CharacterRig.FindFormColliders(fixture.Root) :: CharacterRig.FormColliders
	for _, part in { fixture.Root, pieces.KidWaist :: BasePart, pieces.KidTop } do
		if #Workspace:GetPartsInPart(part, params) > 0 then
			return true
		end
	end
	return false
end

return function(t: TestKit.Context)
	t.it("rings cover the kid capsule where it is wider than the squid, never demanding less than its radius", function()
		local rings = FormFit.Rings
		t.expect(#rings).toBeGreaterThanOrEqual(6)
		local kid = CharacterRig.GetFormExtents("Kid")
		for index, ring in rings do
			t.expect(ring.Clearance).toBeGreaterThanOrEqual(ring.Radius)
			t.expect(ring.Height).toBeGreaterThan(kid.Bottom)
			t.expect(ring.Height).toBeLessThan(kid.Top)
			if index > 1 then
				t.expect(ring.Height).toBeGreaterThan(rings[index - 1].Height)
			end
		end
	end)

	t.it("fits in the open without moving", function()
		withFixture(function() end, function(fixture)
			local before = fixture.Root.Position
			local ok, push = fixture.Fit:TryKid()
			t.expect(ok).toBe(true)
			t.expect(push.Magnitude).toBeCloseTo(0, 1e-6)
			t.expect(fixture.Root.Position).toBeCloseTo(before, 1e-6)
		end)
	end)

	t.it("pushes the kid away from a wall closer than its radius", function()
		local face = 0.9
		withFixture(function(folder)
			block(folder, Vector3.new(4, 20, 20), BASE + Vector3.new(face + 2, 10, 0))
		end, function(fixture)
			local before = fixture.Root.Position
			local ok, push = fixture.Fit:TryKid()
			t.expect(ok).toBe(true)
			t.expect(push.X).toBeCloseTo(-(BODY.Radius + SKIN - face), 0.03)
			t.expect(push.Y).toBeCloseTo(0, 1e-6)
			t.expect(math.abs(push.Z)).toBeLessThan(0.03)
			t.expect(fixture.Root.Position).toBeCloseTo(before + push, 1e-4)
			local pieces = CharacterRig.FindFormColliders(fixture.Root) :: CharacterRig.FormColliders
			t.expect(pieces.KidTop.Position.X).toBeCloseTo(fixture.Root.Position.X, 1e-4) -- the pieces moved along
			t.expect(kidOverlaps(fixture)).toBe(false)
		end)
	end)

	t.it("pushes the kid off low cover the squid touches", function()
		local face = 0.8 -- a squid pressed against 2-stud cover stands about this far from it
		withFixture(function(folder)
			block(folder, Vector3.new(4, 2, 12), BASE + Vector3.new(face + 2, 1, 0))
		end, function(fixture)
			local ok, push = fixture.Fit:TryKid()
			t.expect(ok).toBe(true)
			t.expect(push.X).toBeLessThan(0)
			t.expect(push.Magnitude).toBeLessThanOrEqual(BODY.FormFitMaxPush)
			t.expect(kidOverlaps(fixture)).toBe(false)
		end)
	end)

	t.it("finds no room under a 3-stud gap and moves nothing", function()
		withFixture(function(folder)
			block(folder, Vector3.new(20, 2, 20), BASE + Vector3.new(0, 4, 0)) -- underside 3 studs up
		end, function(fixture)
			local before = fixture.Root.CFrame
			local ok, push = fixture.Fit:TryKid()
			t.expect(ok).toBe(false)
			t.expect(push.Magnitude).toBeCloseTo(0, 1e-6)
			t.expect(fixture.Root.Position).toBeCloseTo(before.Position, 1e-6)
		end)
	end)

	t.it("finds no room in a corridor narrower than the kid and moves nothing", function()
		withFixture(function(folder)
			block(folder, Vector3.new(4, 20, 20), BASE + Vector3.new(1.2 + 2, 10, 0))
			block(folder, Vector3.new(4, 20, 20), BASE - Vector3.new(1.2 + 2, -10, 0))
		end, function(fixture)
			local before = fixture.Root.Position
			local ok = fixture.Fit:TryKid()
			t.expect(ok).toBe(false)
			t.expect(fixture.Root.Position).toBeCloseTo(before, 1e-6)
		end)
	end)
end
