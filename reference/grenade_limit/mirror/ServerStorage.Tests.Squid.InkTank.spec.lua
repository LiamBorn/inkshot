--!strict
--[[
	Ink tank refill by squid state (CharacterService CombatantStore; Reference/INKWAVE_Movement.md §5):
	swimming AND wall swimming refill 42/s immediately (empty -> full in ~2.4 s), an exposed squid (dry
	ground, enemy ink, air) 4.5/s without the kid delay, a kid 9/s only after 0.9 s without ink use
	(also in the air); the server state decides, so a swim jump (SquidAir in its very step, Q7) never
	refills at the swim rate. Fake players and a fake clock; nothing touches the place.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local CombatantStore = require(ServerScriptService.Server.Services.CharacterService.CombatantStore)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Id = CharacterState.Id
local INK = PlayerConfig.Ink
local TICK = 1 / 60

type Harness = { Store: CombatantStore.Store, Now: { Value: number }, Id: number }

local function harness(state: number): Harness
	local now = { Value = 100 }
	local store = CombatantStore.new({
		RecordsFolder = Instance.new("Folder"),
		Clock = function(): number
			return now.Value
		end,
		ServerClock = function(): number
			return 5000
		end,
	})
	local combatant = store:RegisterBot("InkBot")
	store:AttachCharacter(combatant.Id, Instance.new("Model"), nil)
	if state ~= Id.KidAir then
		store:SetState(combatant.Id, state, "Test")
	end
	return { Store = store, Now = now, Id = combatant.Id }
end

-- Advances `seconds` in 60 Hz ticks; returns the ink gained.
local function advance(h: Harness, seconds: number): number
	local before = h.Store:GetInk(h.Id)
	for _ = 1, math.floor(seconds / TICK + 0.5) do
		h.Now.Value += TICK
		h.Store:Tick(TICK)
	end
	return h.Store:GetInk(h.Id) - before
end

return function(t: TestKit.Context)
	t.it("refills 42/s while swimming or wall swimming, right after spending", function()
		for _, state in { Id.SquidSwimming, Id.SquidWallSwimming } do
			local h = harness(state)
			t.expect(h.Store:TryConsumeInk(h.Id, 60)).toBe(true)
			t.expect(advance(h, 0.5)).toBeCloseTo(INK.RefillSubmerged * 0.5, 0.05)
		end
	end)

	t.it("fills an empty tank in ~2.4 s while swimming (INKWAVE derived)", function()
		local h = harness(Id.SquidSwimming)
		h.Store:AddInk(h.Id, -INK.Max)
		t.expect(h.Store:GetInk(h.Id)).toBe(0)
		local elapsed = 0
		while h.Store:GetInk(h.Id) < INK.Max and elapsed < 5 do
			advance(h, TICK)
			elapsed += TICK
		end
		t.expect(elapsed).toBeCloseTo(INK.Max / INK.RefillSubmerged, 0.05)
	end)

	t.it("refills an exposed squid (dry, enemy ink, air) at 4.5/s with no delay", function()
		for _, state in { Id.SquidDry, Id.SquidEnemyInk, Id.SquidAir } do
			local h = harness(state)
			t.expect(h.Store:TryConsumeInk(h.Id, 50)).toBe(true)
			t.expect(advance(h, 1)).toBeCloseTo(INK.RefillSquidExposed, 0.05)
		end
	end)

	t.it("refills a kid only after the 0.9 s delay (ground, air and enemy ink alike)", function()
		for _, state in { Id.KidGround, Id.KidAir, Id.KidEnemyInk } do
			local h = harness(state)
			t.expect(h.Store:TryConsumeInk(h.Id, 50)).toBe(true)
			t.expect(advance(h, INK.RefillKidDelay - 0.05)).toBeCloseTo(0, 1e-9)
			t.expect(advance(h, 1)).toBeCloseTo(INK.RefillKid * (1 - 0.05), 0.2)
		end
	end)

	t.it("switches rate with the server state: a swim jump refills at the exposed rate", function()
		local h = harness(Id.SquidSwimming)
		t.expect(h.Store:TryConsumeInk(h.Id, 80)).toBe(true)
		local swimming = advance(h, 0.25)
		h.Store:SetState(h.Id, Id.SquidAir, "Test") -- the jump step itself is already SquidAir (Q7)
		local airborne = advance(h, 0.25)
		t.expect(swimming).toBeCloseTo(INK.RefillSubmerged * 0.25, 0.05)
		t.expect(airborne).toBeCloseTo(INK.RefillSquidExposed * 0.25, 0.05)
	end)

	t.it("does not refill while InkRefillLocked, even submerged", function()
		local h = harness(Id.SquidSwimming)
		t.expect(h.Store:TryConsumeInk(h.Id, 50)).toBe(true)
		h.Store:AddModifier(h.Id, CharacterState.Modifier.InkRefillLocked, 0.5)
		t.expect(advance(h, 0.4)).toBeCloseTo(0, 1e-9)
		t.expect(advance(h, 0.5)).toBeGreaterThan(0)
	end)
end
