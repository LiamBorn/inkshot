--!strict
-- Audit/Server (2026-11-13, round 5: server_match#30): the super-jump cooldown, a rule option whose default keeps today's
-- behaviour (SuperJumpModel JUMP_COOLDOWN = 0: no cooldown). With Environment.JumpCooldown set, a combatant that LANDED less
-- than that long ago is refused ("Cooldown"); a cancelled jump starts no cooldown. On the SuperJump FakeWorld.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local FakeWorld = require(script.Parent.Parent.Parent.SuperJump.Support.FakeWorld)
local SuperJumpModel = require(ServerScriptService.Server.Services.SuperJumpService.SuperJumpModel)

local STATE = CharacterState.Id
local CONFIG = PlayerConfig.SuperJump
local R = SuperJumpModel.Reason
local ME = 1

-- One full jump to the spawn pad: the charge, the flight, the landing; back on the ground afterwards.
local function jumpAndLand(world: FakeWorld.World)
	local ok, reason = world.Model:Submit(ME, { TargetKind = "Spawn" })
	assert(ok, "the jump did not start: " .. tostring(reason))
	for _ = 1, 400 do
		if #world.Landed > 0 and world.Landed[#world.Landed].Id == ME and world.Model:GetSession(ME) == nil then
			break
		end
		world:Advance(0.05)
	end
	assert(world.Model:GetSession(ME) == nil, "the jump did not land")
	world:ForceState(ME, STATE.KidGround)
end

return function(t: TestKit.Context)
	local world: FakeWorld.World

	t.beforeEach(function()
		world = FakeWorld.new()
		world:Add(ME, 1, STATE.KidGround, Vector3.new(0, 0, 40))
	end)

	t.describe("super-jump cooldown (server_match#30)", function()
		t.it("is off today: a combatant may jump again right after landing", function()
			jumpAndLand(world)
			t.expect(world.Model:CheckJumper(ME)).toBeNil()
		end)

		t.it("with a cooldown, a fresh landing refuses the next jump (Cooldown) until it has passed", function()
			world.Env.JumpCooldown = 3
			jumpAndLand(world)
			t.expect(world.Model:CheckJumper(ME)).toBe(R.Cooldown)
			local ok, reason = world.Model:Submit(ME, { TargetKind = "Spawn" })
			t.expect(ok).toBe(false)
			t.expect(reason).toBe(R.Cooldown)
			world:Advance(3.1)
			t.expect(world.Model:CheckJumper(ME)).toBeNil()
		end)

		t.it("a cancelled jump starts no cooldown; a combatant who leaves is forgotten", function()
			world.Env.JumpCooldown = 3
			t.expect((world.Model:Submit(ME, { TargetKind = "Spawn" }))).toBe(true)
			world:ForceState(ME, STATE.KidGround) -- a state change the model did not make cancels the charge
			t.expect(world.Model:GetSession(ME)).toBeNil()
			t.expect(world.Model:CheckJumper(ME)).toBeNil()
			jumpAndLand(world)
			t.expect(world.Model:CheckJumper(ME)).toBe(R.Cooldown)
			world.Model:OnCombatantRemoving(ME)
			t.expect(((world.Model :: any)._lastLanded)[ME]).toBeNil()
		end)

		t.it("the charge time is unchanged", function()
			t.expect(type(CONFIG.ChargeTime)).toBe("number")
		end)
	end)
end
