--!strict
--[[
	CharacterRig form colliders (Chat 06B, Reference/INKWAVE_Movement.md §2, §4.1): the kid capsule is
	1.4 .. 5.8 studs above the feet (radius 1.52), the squid ball 0.64 .. 2.2 (radius 0.78, INKWAVE's
	squid capsule with its radius clamped to half its height); only the current form's pieces collide;
	the root keeps its size and the feet offset (2.92) every GetFeetOffset user relies on; the pieces
	are never turned into visual parts; the hidden gameplay character loses Roblox's default Animate
	script. Unparented rigs (Edit mode).
]]

local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local BODY = PlayerConfig.Body
local EPS = 1e-4

local function groupRegistered(name: string): boolean
	local ok, registered = pcall(PhysicsService.IsCollisionGroupRegistered, PhysicsService, name)
	return ok and registered == true
end

local function botRig(): (Model, BasePart)
	local model = CharacterRig.BuildBotCharacter("GrateSpecBot")
	local root = CharacterRig.ConfigureCharacter(model) :: BasePart
	return model, root
end

-- Height above the feet of a piece's lowest / highest point (balls and the vertical cylinder).
local function span(root: BasePart, part: BasePart, radius: number): (number, number)
	local feetY = root.Position.Y - CharacterRig.GetFeetOffset()
	local half = if (part :: Part).Shape == Enum.PartType.Cylinder then part.Size.X / 2 else radius
	return part.Position.Y - half - feetY, part.Position.Y + half - feetY
end

return function(t: TestKit.Context)
	t.it("keeps the root and the feet offset unchanged", function()
		t.expect(CharacterRig.GetFeetOffset()).toBeCloseTo(BODY.KidBodyLift + BODY.Radius, EPS)
		t.expect(CharacterRig.GetColliderSize()).toBeCloseTo(Vector3.one * 2 * BODY.Radius, EPS)
		local model, root = botRig()
		t.expect((root :: any).Shape).toBe(Enum.PartType.Ball)
		t.expect(root.Size).toBeCloseTo(CharacterRig.GetColliderSize(), EPS)
		t.expect(CharacterRig.IsConfigured(model)).toBe(true)
		model:Destroy()
	end)

	t.it("reports INKWAVE's form extents", function()
		local kid = CharacterRig.GetFormExtents("Kid")
		t.expect(kid.Bottom).toBeCloseTo(BODY.KidBodyLift, EPS)
		t.expect(kid.Top).toBeCloseTo(BODY.KidHeight, EPS)
		t.expect(kid.Radius).toBeCloseTo(BODY.Radius, EPS)
		local squid = CharacterRig.GetFormExtents("Squid")
		t.expect(squid.Bottom).toBeCloseTo(BODY.SquidBodyLift, EPS)
		t.expect(squid.Top).toBeCloseTo(BODY.SquidHeight, EPS)
		t.expect(squid.Radius).toBeCloseTo((BODY.SquidHeight - BODY.SquidBodyLift) / 2, EPS)
	end)

	t.it("builds welded, massless pieces that span the kid capsule and the squid ball", function()
		local model, root = botRig()
		local colliders = CharacterRig.FindFormColliders(root)
		t.expect(colliders).never.toBeNil()
		local pieces = colliders :: CharacterRig.FormColliders
		local waist = pieces.KidWaist :: BasePart
		t.expect(waist).never.toBeNil()
		t.expect((waist :: any).Shape).toBe(Enum.PartType.Cylinder)
		t.expect(math.abs(waist.CFrame.RightVector.Y)).toBeCloseTo(1, EPS) -- axis vertical
		t.expect((pieces.KidTop :: any).Shape).toBe(Enum.PartType.Ball)
		t.expect((pieces.Squid :: any).Shape).toBe(Enum.PartType.Ball)

		-- Kid: root ball bottom .. top ball top = 1.4 .. 5.8; waist between the ball centres.
		local rootBottom = span(root, root, BODY.Radius)
		local _, kidTop = span(root, pieces.KidTop, BODY.Radius)
		t.expect(rootBottom).toBeCloseTo(BODY.KidBodyLift, 1e-3)
		t.expect(kidTop).toBeCloseTo(BODY.KidHeight, 1e-3)
		local waistBottom, waistTop = span(root, waist, BODY.Radius)
		t.expect(waistBottom).toBeCloseTo(CharacterRig.GetFeetOffset(), 1e-3)
		t.expect(waistTop).toBeCloseTo(BODY.KidHeight - BODY.Radius, 1e-3)
		-- Squid: 0.64 .. 2.2.
		local squid = CharacterRig.GetFormExtents("Squid")
		local squidBottom, squidTop = span(root, pieces.Squid, squid.Radius)
		t.expect(squidBottom).toBeCloseTo(BODY.SquidBodyLift, 1e-3)
		t.expect(squidTop).toBeCloseTo(BODY.SquidHeight, 1e-3)

		for _, piece in { waist, pieces.KidTop, pieces.Squid } do
			t.expect(piece.Parent).toBe(root)
			t.expect(piece.Massless).toBe(true)
			t.expect(piece.CanTouch).toBe(false)
			t.expect(piece.Anchored).toBe(false)
			t.expect(CharacterRig.IsColliderPart(piece)).toBe(true)
			local weld = piece:FindFirstChildOfClass("Weld")
			t.expect(weld).never.toBeNil()
			if weld ~= nil then
				t.expect(weld.Part0).toBe(root)
				t.expect(weld.Part1).toBe(piece)
			end
			local properties: PhysicalProperties? = piece.CustomPhysicalProperties
			t.expect(properties).never.toBeNil()
			t.expect((properties :: PhysicalProperties).Friction).toBeCloseTo(BODY.ColliderFriction, EPS)
		end
		if groupRegistered(CharacterRig.CollisionGroups.Squid) then
			t.expect(pieces.Squid.CollisionGroup).toBe(CharacterRig.CollisionGroups.Squid)
			t.expect(pieces.KidTop.CollisionGroup).toBe(CharacterRig.CollisionGroups.Body)
		end
		model:Destroy()
	end)

	t.it("switches which pieces collide with the form (the root stays queryable)", function()
		local model, root = botRig()
		local pieces = CharacterRig.FindFormColliders(root) :: CharacterRig.FormColliders
		local waist = pieces.KidWaist :: BasePart
		-- Spawned in kid form.
		t.expect(CharacterRig.GetColliderForm(root)).toBe("Kid")
		t.expect(root.CanCollide).toBe(true)
		t.expect(waist.CanCollide).toBe(true)
		t.expect(pieces.KidTop.CanCollide).toBe(true)
		t.expect(pieces.Squid.CanCollide).toBe(false)
		CharacterRig.SetColliderForm(root, "Squid")
		t.expect(CharacterRig.GetColliderForm(root)).toBe("Squid")
		t.expect(root.CanCollide).toBe(false)
		t.expect(root.CanQuery).toBe(true)
		t.expect(waist.CanCollide).toBe(false)
		t.expect(waist.CanQuery).toBe(false)
		t.expect(pieces.KidTop.CanCollide).toBe(false)
		t.expect(pieces.Squid.CanCollide).toBe(true)
		CharacterRig.SetColliderForm(root, "Kid")
		t.expect(root.CanCollide).toBe(true)
		t.expect(pieces.KidTop.CanCollide).toBe(true)
		t.expect(pieces.Squid.CanCollide).toBe(false)
		model:Destroy()
	end)

	t.it("re-configuring keeps the pieces as colliders, never visual parts; IsConfigured needs them", function()
		local model, root = botRig()
		CharacterRig.ConfigureCharacter(model)
		local pieces = CharacterRig.FindFormColliders(root) :: CharacterRig.FormColliders
		t.expect(#root:GetChildren()).toBeGreaterThanOrEqual(3)
		t.expect(pieces.KidTop.CanCollide).toBe(true)
		t.expect(pieces.KidTop.Massless).toBe(true)
		t.expect(pieces.KidTop.CollisionGroup ~= CharacterRig.CollisionGroups.Visual).toBe(true)
		-- A part that only shares the name (not a child of the root) is a visual part.
		local impostor = Instance.new("Part")
		impostor.Name = CharacterRig.ColliderNames.KidTop
		impostor.Parent = model
		t.expect(CharacterRig.IsColliderPart(impostor)).toBe(false)
		CharacterRig.ConfigureDescendant(root, impostor)
		t.expect(impostor.CanCollide).toBe(false)
		t.expect(impostor.CanQuery).toBe(false)
		pieces.Squid:Destroy()
		t.expect(CharacterRig.IsConfigured(model)).toBe(false)
		model:Destroy()
	end)

	t.it("removes Roblox's default Animate script from the gameplay character (only that one)", function()
		local model = Instance.new("Model")
		model.Name = "GrateSpecPlayer"
		local root = Instance.new("Part")
		root.Name = CharacterRig.RootName
		root.Parent = model
		local humanoid = Instance.new("Humanoid")
		humanoid.Parent = model
		local animate = Instance.new("LocalScript")
		animate.Name = CharacterRig.DefaultAnimateName
		animate.Parent = model
		local hat = Instance.new("Part")
		hat.Name = "Hat"
		hat.Parent = model
		local nested = Instance.new("Script")
		nested.Name = CharacterRig.DefaultAnimateName
		nested.Parent = hat
		CharacterRig.ConfigureCharacter(model)
		t.expect(model:FindFirstChild(CharacterRig.DefaultAnimateName)).toBeNil()
		t.expect(nested.Parent).toBe(hat)
		t.expect(humanoid.EvaluateStateMachine).toBe(false)
		-- A late Animate (added after the spawn) goes through ConfigureDescendant too.
		local late = Instance.new("LocalScript")
		late.Name = CharacterRig.DefaultAnimateName
		late.Parent = model
		CharacterRig.ConfigureDescendant(root, late)
		t.expect(late.Parent).toBeNil()
		model:Destroy()
	end)
end
