--!strict
-- Tests for CharacterVisualController/Binder (Chat 18): records <-> characters pairing, with plain
-- folders standing in for ReplicatedStorage and Workspace (Edit mode, no services needed).
-- The place uses deferred signals, so every mutation is followed by flush() (one task.wait()).

local StarterPlayer = game:GetService("StarterPlayer")

local Binder = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.Binder)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

type Fixture = {
	Root: Folder,
	Replicated: Folder,
	World: Folder,
	Binder: Binder.Binder,
	Bound: { [number]: Binder.Binding },
	BindCount: number,
	UnbindCount: number,
}

local function makeFixture(): Fixture
	local root = Instance.new("Folder")
	root.Name = "Chat18_BinderSpec"
	local replicated = Instance.new("Folder")
	replicated.Name = "FakeReplicatedStorage"
	replicated.Parent = root
	local world = Instance.new("Folder")
	world.Name = "FakeWorkspace"
	world.Parent = root
	local fixture: Fixture = {
		Root = root,
		Replicated = replicated,
		World = world,
		Binder = nil :: any,
		Bound = {},
		BindCount = 0,
		UnbindCount = 0,
	}
	fixture.Binder = Binder.new({
		CombatantsParent = replicated,
		BotsParent = world,
		Players = nil,
		OnBind = function(binding)
			fixture.Bound[binding.Id] = binding
			fixture.BindCount += 1
		end,
		OnUnbind = function(binding)
			if fixture.Bound[binding.Id] == binding then
				fixture.Bound[binding.Id] = nil
			end
			fixture.UnbindCount += 1
		end,
	})
	fixture.Binder:Start()
	return fixture
end

local function flush()
	task.wait()
end

local function folder(parent: Instance, name: string): Folder
	local created = Instance.new("Folder")
	created.Name = name
	created.Parent = parent
	flush()
	return created
end

local function record(combatants: Instance, id: number): Folder
	local created = Instance.new("Folder")
	created.Name = tostring(id)
	created:SetAttribute("Id", id)
	created:SetAttribute("State", 1)
	created.Parent = combatants
	flush()
	return created
end

local function character(bots: Instance, id: number?, withRoot: boolean?): Model
	local model = Instance.new("Model")
	model.Name = "Bot" .. tostring(id)
	if id then
		model:SetAttribute("CombatantId", id)
	end
	if withRoot ~= false then
		local root = Instance.new("Part")
		root.Name = "HumanoidRootPart"
		root.Parent = model
	end
	model.Parent = bots
	flush()
	return model
end

return function(t: TestKit.Context)
	local fixture: Fixture
	t.beforeEach(function()
		fixture = makeFixture()
	end)
	t.afterEach(function()
		fixture.Binder:Destroy()
		fixture.Root:Destroy()
	end)

	t.it("binds when a record and a character with a root both exist (either order)", function()
		local combatants = folder(fixture.Replicated, "Combatants")
		local bots = folder(fixture.World, "BotCharacters")
		record(combatants, 7)
		t.expect(fixture.Bound[7]).toBeNil()
		local model = character(bots, 7)
		t.expect(fixture.Bound[7]).never.toBeNil()
		t.expect(fixture.Bound[7].Character).toBe(model)

		character(bots, 8)
		t.expect(fixture.Bound[8]).toBeNil()
		record(combatants, 8)
		t.expect(fixture.Bound[8]).never.toBeNil()
	end)

	t.it("finds folders created after Start and characters whose id or root arrive late", function()
		local bots = folder(fixture.World, "BotCharacters")
		local model = character(bots, nil, false)
		local combatants = folder(fixture.Replicated, "Combatants")
		record(combatants, 3)
		t.expect(fixture.Bound[3]).toBeNil()
		model:SetAttribute("CombatantId", 3)
		flush()
		t.expect(fixture.Bound[3]).toBeNil() -- no root yet
		local root = Instance.new("Part")
		root.Name = "HumanoidRootPart"
		root.Parent = model
		flush()
		t.expect(fixture.Bound[3]).never.toBeNil()
		t.expect(fixture.Bound[3].Root).toBe(root)
	end)

	t.it("hides the bound character locally and restores it on unbind", function()
		local combatants = folder(fixture.Replicated, "Combatants")
		local bots = folder(fixture.World, "BotCharacters")
		local rec = record(combatants, 5)
		local model = character(bots, 5)
		local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
		t.expect(root.LocalTransparencyModifier).toBe(1)
		local extra = Instance.new("Part")
		extra.Parent = model
		flush()
		t.expect(extra.LocalTransparencyModifier).toBe(1) -- parts added later are hidden too
		rec:Destroy()
		flush()
		t.expect(fixture.Bound[5]).toBeNil()
		t.expect(root.LocalTransparencyModifier).toBe(0)
	end)

	t.it("switches off emitters and lights of the hidden character and restores them on unbind", function()
		local combatants = folder(fixture.Replicated, "Combatants")
		local bots = folder(fixture.World, "BotCharacters")
		local rec = record(combatants, 6)
		local model = character(bots, 6)
		local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Parent = root
		local light = Instance.new("PointLight")
		light.Enabled = false -- already off: must stay off afterwards
		light.Parent = root
		flush()
		t.expect(sparkles.Enabled).toBe(false)
		sparkles.Enabled = true -- something re-enables it
		fixture.Binder:EnforceHidden()
		t.expect(sparkles.Enabled).toBe(false)
		rec:Destroy()
		flush()
		t.expect(sparkles.Enabled).toBe(true)
		t.expect(light.Enabled).toBe(false)
	end)

	t.it("unbinds when the character or the record goes away and rebinds a new character", function()
		local combatants = folder(fixture.Replicated, "Combatants")
		local bots = folder(fixture.World, "BotCharacters")
		record(combatants, 9)
		local first = character(bots, 9)
		t.expect(fixture.Bound[9].Character).toBe(first)
		first:Destroy()
		flush()
		t.expect(fixture.Bound[9]).toBeNil()
		local second = character(bots, 9)
		t.expect(fixture.Bound[9].Character).toBe(second)
		t.expect(fixture.UnbindCount).toBe(1)
		-- a newer character with the same id replaces the old one
		local third = character(bots, 9)
		t.expect(fixture.Bound[9].Character).toBe(third)
		third:Destroy()
		flush()
		t.expect(fixture.Bound[9].Character).toBe(second)
	end)

	t.it("uses the folder name when the Id attribute is missing and follows id changes", function()
		local combatants = folder(fixture.Replicated, "Combatants")
		local bots = folder(fixture.World, "BotCharacters")
		local rec = Instance.new("Folder")
		rec.Name = "12"
		rec.Parent = combatants
		flush()
		character(bots, 12)
		t.expect(fixture.Bound[12]).never.toBeNil()
		rec:SetAttribute("Id", 13)
		flush()
		t.expect(fixture.Bound[12]).toBeNil()
		character(bots, 13)
		t.expect(fixture.Bound[13]).never.toBeNil()
	end)

	t.it("ignores characters without a combatant id and non-model children", function()
		local combatants = folder(fixture.Replicated, "Combatants")
		local bots = folder(fixture.World, "BotCharacters")
		record(combatants, 1)
		character(bots, nil)
		local part = Instance.new("Part")
		part.Parent = bots
		flush()
		t.expect(fixture.BindCount).toBe(0)
	end)

	t.it("unbinds everything on Destroy", function()
		local combatants = folder(fixture.Replicated, "Combatants")
		local bots = folder(fixture.World, "BotCharacters")
		for id = 1, 4 do
			record(combatants, id)
			character(bots, id)
		end
		t.expect(fixture.BindCount).toBe(4)
		fixture.Binder:Destroy()
		t.expect(fixture.UnbindCount).toBe(4)
		t.expect((next(fixture.Bound))).toBeNil()
	end)
end
