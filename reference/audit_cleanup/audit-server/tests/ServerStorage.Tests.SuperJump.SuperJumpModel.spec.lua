--!strict
--[[
	SuperJump/SuperJumpModel — the server rules on a FakeWorld: target validation, the charge ->
	travel -> landing flow and its timings, the landing spot, invulnerability (GAMEPLAY Q5), no hard
	landing state (Q3), every cancellation rule (death Q6, target lost at the end of the charge,
	removed combatants, controls locked, player cancel refused) and SuperJumpOnRespawn plans.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local FakeWorld = require(script.Parent.Support.FakeWorld)
local SuperJumpMath = require(ServerScriptService.Server.Services.SuperJumpService.SuperJumpMath)
local SuperJumpModel = require(ServerScriptService.Server.Services.SuperJumpService.SuperJumpModel)

local STATE = CharacterState.Id
local INVULNERABLE = CharacterState.Modifier.Invulnerable
local SPAWN_PROTECTED = CharacterState.Modifier.SpawnProtected
local CONFIG = PlayerConfig.SuperJump
local R = SuperJumpModel.Reason

local ME, ALLY, ALLY2, ENEMY = 1, 2, 3, 9

local function spawnRequest(): any
	return { TargetKind = "Spawn" }
end

local function allyRequest(id: number): any
	return { TargetKind = "Combatant", TargetCombatantId = id }
end

return function(t: TestKit.Context)
	local world: FakeWorld.World

	t.beforeEach(function()
		world = FakeWorld.new()
		world:Add(ME, 1, STATE.KidGround, Vector3.new(0, 0, 40))
		world:Add(ALLY, 1, STATE.KidGround, Vector3.new(30, 0, -20))
		world:Add(ALLY2, 1, STATE.SquidSwimming, Vector3.new(-30, 0, 0))
		world:Add(ENEMY, 2, STATE.KidGround, Vector3.new(0, 0, 60))
	end)

	t.describe("validation", function()
		t.it("accepts the spawn pad and living teammates from every state that may super jump", function()
			for _, state in { STATE.KidGround, STATE.KidEnemyInk, STATE.SquidDry, STATE.SquidSwimming, STATE.SquidWallSwimming, STATE.SquidEnemyInk } do
				world = FakeWorld.new()
				world:Add(ME, 1, state, Vector3.new(0, 0, 40))
				local ok, reason = world.Model:Submit(ME, spawnRequest())
				t.expect(ok).toBe(true)
				t.expect(reason).toBeNil()
				t.expect(world.Combatants[ME].State).toBe(STATE.SuperJumpCharge)
			end
		end)

		t.it("refuses airborne, rolling, special and dead jumpers, and locked controls", function()
			for _, state in { STATE.KidAir, STATE.SquidAir, STATE.DodgeRoll, STATE.SpecialLocked } do
				world.Combatants[ME].State = state
				local ok, reason = world.Model:Submit(ME, spawnRequest())
				t.expect(ok).toBe(false)
				t.expect(reason).toBe(R.State)
			end
			world.Combatants[ME].State = STATE.Dead
			t.expect(select(2, world.Model:Submit(ME, spawnRequest()))).toBe(R.PlansDisabled)
			world.Combatants[ME].State = STATE.KidGround
			world.ControlsLocked = true
			t.expect(select(2, world.Model:Submit(ME, spawnRequest()))).toBe(R.ControlsLocked)
			world.ControlsLocked = false
			world.Combatants[ME].Feet = nil
			t.expect(select(2, world.Model:Submit(ME, spawnRequest()))).toBe(R.NoCharacter)
		end)

		t.it("refuses a second jump while one runs (Busy)", function()
			t.expect((world.Model:Submit(ME, spawnRequest()))).toBe(true)
			local ok, reason = world.Model:Submit(ME, allyRequest(ALLY))
			t.expect(ok).toBe(false)
			t.expect(reason).toBe(R.Busy)
		end)

		t.it("refuses bad targets: self, unknown, enemy, dead, mid-jump, no spawn pad, malformed", function()
			t.expect(select(2, world.Model:Submit(ME, allyRequest(ME)))).toBe(R.Self)
			t.expect(select(2, world.Model:Submit(ME, allyRequest(77)))).toBe(R.UnknownTarget)
			t.expect(select(2, world.Model:Submit(ME, allyRequest(ENEMY)))).toBe(R.NotTeammate)
			world.Combatants[ALLY].State = STATE.Dead
			t.expect(select(2, world.Model:Submit(ME, allyRequest(ALLY)))).toBe(R.TargetDead)
			world.Combatants[ALLY].State = STATE.KidGround
			world.Combatants[ALLY].Feet = nil
			t.expect(select(2, world.Model:Submit(ME, allyRequest(ALLY)))).toBe(R.TargetDead)
			world.Combatants[ALLY].Feet = Vector3.new(30, 0, -20)
			t.expect((world.Model:Submit(ALLY2, spawnRequest()))).toBe(true)
			t.expect(select(2, world.Model:Submit(ME, allyRequest(ALLY2)))).toBe(R.TargetJumping)
			world.SpawnPoints[1] = nil :: any
			t.expect(select(2, world.Model:Submit(ME, spawnRequest()))).toBe(R.NoSpawn)
			local malformed: { any } = {
				5,
				"Spawn",
				{},
				{ TargetKind = "Enemy" },
				{ TargetKind = "Combatant" },
				{ TargetKind = "Combatant", TargetCombatantId = 1.5 },
				{ TargetKind = "Combatant", TargetCombatantId = 0 / 0 },
				{ TargetKind = "Combatant", TargetCombatantId = math.huge },
			}
			for _, bad in malformed do
				t.expect(select(2, world.Model:Submit(ME, bad))).toBe(R.BadRequest)
			end
			t.expect(select(2, world.Model:Submit(ME, nil))).toBe(R.BadRequest)
			t.expect(select(2, world.Model:Submit(55, spawnRequest()))).toBe(R.UnknownCombatant)
			t.expect(world.Combatants[ME].State).toBe(STATE.KidGround)
			t.expect(#world:EventsOf(ME)).toBe(0)
		end)

		t.it("flags forged targets as suspicious and ordinary races as not", function()
			t.expect(SuperJumpModel.IsSuspicious(R.NotTeammate)).toBe(true)
			t.expect(SuperJumpModel.IsSuspicious(R.Self)).toBe(true)
			t.expect(SuperJumpModel.IsSuspicious(R.UnknownTarget)).toBe(true)
			t.expect(SuperJumpModel.IsSuspicious(R.BadRequest)).toBe(true)
			t.expect(SuperJumpModel.IsSuspicious(R.TargetDead)).toBe(false)
			t.expect(SuperJumpModel.IsSuspicious(R.Busy)).toBe(false)
			t.expect(SuperJumpModel.IsSuspicious(nil)).toBe(false)
		end)

		t.it("lists the spawn pad and valid teammates as targets", function()
			world.Combatants[ALLY2].State = STATE.Dead
			local targets = world.Model:GetTargets(ME)
			t.expect(#targets).toBe(2)
			t.expect(targets[1].Kind).toBe("Spawn")
			t.expect(targets[1].Position).toEqual(world.SpawnPoints[1])
			t.expect(targets[2].Kind).toBe("Combatant")
			t.expect(targets[2].CombatantId).toBe(ALLY)
			t.expect(targets[2].Position).toEqual(world.Combatants[ALLY].Feet)
			t.expect(#world.Model:GetTargets(404)).toBe(0)
		end)
	end)

	t.describe("charge", function()
		t.it("freezes the jumper in place as a server-held body and warns everyone", function()
			local feet = world.Combatants[ME].Feet
			t.expect((world.Model:Submit(ME, allyRequest(ALLY)))).toBe(true)
			t.expect(world.Begun[ME]).toBe(1)
			t.expect(world.WeaponResets).toEqual({ ME }) -- INKWAVE resets the weapon runner
			local charge = world:EventsOf(ME, "Charge")
			t.expect(#charge).toBe(1)
			t.expect(charge[1].OnlyTo).toBeNil() -- every client, enemies included
			t.expect(charge[1].Event.From).toEqual(feet)
			t.expect(charge[1].Event.To).toEqual(world.Combatants[ALLY].Feet)
			t.expect(charge[1].Event.StartTime).toBe(world.Time)
			world:Advance(0.5)
			local pose = world:LastPose(ME) :: FakeWorld.Pose
			t.expect(pose.Feet).toEqual(feet)
			t.expect(pose.Velocity).toEqual(Vector3.zero)
			t.expect(pose.Collide).toBe(true)
			t.expect(world.Combatants[ME].State).toBe(STATE.SuperJumpCharge)
			t.expect(world.Combatants[ME].Modifiers[INVULNERABLE]).toBeNil() -- vulnerable while charging
		end)

		t.it("launches exactly when ChargeTime has passed", function()
			world.Model:Submit(ME, spawnRequest())
			local start = world.Time
			world:Advance(CONFIG.ChargeTime - 0.02, 0.01)
			t.expect(world.Combatants[ME].State).toBe(STATE.SuperJumpCharge)
			world:Advance(0.03, 0.01)
			t.expect(world.Combatants[ME].State).toBe(STATE.SuperJumpTravel)
			local launch = world:EventsOf(ME, "Launch")[1]
			t.expect(launch.Event.StartTime - start).toBeGreaterThanOrEqual(CONFIG.ChargeTime - 1e-9)
			t.expect(launch.Event.StartTime - start).toBeLessThan(CONFIG.ChargeTime + 0.011)
		end)
	end)

	t.describe("travel and landing", function()
		t.it("flies the INKWAVE arc to the spawn pad, invulnerable, and lands as KidAir with a splat", function()
			local from = world.Combatants[ME].Feet :: Vector3
			local pad = world.SpawnPoints[1]
			world.Model:Submit(ME, spawnRequest())
			world:Advance(CONFIG.ChargeTime + 0.001)
			local launch = world:EventsOf(ME, "Launch")[1].Event
			local flight = SuperJumpMath.PlanFlight(from, pad)
			t.expect(launch.From).toEqual(from)
			t.expect(launch.To).toEqual(pad)
			t.expect((launch.LandTime :: number) - launch.StartTime).toBeCloseTo(flight.Duration, 1e-9)
			t.expect(world.Combatants[ME].Modifiers[INVULNERABLE]).toBeCloseTo(flight.Duration + 0.2, 1e-9)
			t.expect(world.Combatants[ME].Modifiers[SPAWN_PROTECTED]).toBeNil() -- Q5: separate modifiers

			-- halfway: on the arc, above the line, no collision
			world:Advance(flight.Duration * 0.5)
			local pose = world:LastPose(ME) :: FakeWorld.Pose
			local k = (world.Time - launch.StartTime) / flight.Duration
			t.expect((pose.Feet - SuperJumpMath.PositionAt(flight, k)).Magnitude).toBeLessThan(1e-6)
			t.expect(pose.Collide).toBe(false)
			t.expect(pose.Feet.Y).toBeGreaterThan(40)
			t.expect(world.Combatants[ME].State).toBe(STATE.SuperJumpTravel)

			world:Advance(flight.Duration * 0.5 + 0.05)
			t.expect(world.Combatants[ME].State).toBe(STATE.KidAir) -- the clients never hard-land from it (Q3)
			local ended = world.Ended[ME][1]
			t.expect(ended.Feet).toEqual(pad)
			t.expect(ended.Velocity).toEqual(Vector3.new(0, -48, 0))
			t.expect(#world.Paints).toBe(1)
			t.expect(world.Paints[1].Center).toEqual(pad + Vector3.new(0, 1.2, 0))
			t.expect(world.Paints[1].Radius).toBe(5.6)
			t.expect(world.Graces[#world.Graces].Seconds).toBe(CONFIG.LandingGrace)
			local land = world:EventsOf(ME, "Land")
			t.expect(#land).toBe(1)
			t.expect(land[1].Event.To).toEqual(pad)
			t.expect(#world.Landed).toBe(1)
			t.expect(world.Landed[1].Position).toEqual(pad)
			t.expect(world.Model:IsJumping(ME)).toBe(false)
		end)

		t.it("lands 4.4 studs short of a teammate when the floor there is walkable and clear", function()
			local allyFeet = world.Combatants[ALLY].Feet :: Vector3
			world.Model:Submit(ME, allyRequest(ALLY))
			world:Advance(CONFIG.ChargeTime + 0.001)
			local launch = world:EventsOf(ME, "Launch")[1].Event
			local to = launch.To :: Vector3
			local flat = Vector3.new(to.X - allyFeet.X, 0, to.Z - allyFeet.Z)
			t.expect(flat.Magnitude).toBeCloseTo(CONFIG.TeammateOffset, 1e-6)
			-- on the jumper's side
			local jumper = world.Combatants[ME].Feet :: Vector3
			t.expect((to - jumper).Magnitude).toBeLessThan((allyFeet - jumper).Magnitude)
		end)

		t.it("snapshots the landing spot at launch: a teammate who moves later does not change it", function()
			world.Model:Submit(ME, allyRequest(ALLY))
			world:Advance(CONFIG.ChargeTime + 0.001)
			local to = world:EventsOf(ME, "Launch")[1].Event.To
			world.Combatants[ALLY].Feet = Vector3.new(-50, 0, -50)
			world:Advance(2)
			t.expect(world.Ended[ME][1].Feet).toEqual(to)
		end)

		t.it("falls back to the teammate's feet when the probe finds no clear walkable floor", function()
			local allyFeet = world.Combatants[ALLY].Feet
			for _, ground in { { Hit = false, Y = 0, NormalY = 1, Clear = true }, { Hit = true, Y = 0, NormalY = 0.5, Clear = true }, { Hit = true, Y = 0, NormalY = 1, Clear = false } } do
				world = FakeWorld.new()
				world:Add(ME, 1, STATE.KidGround, Vector3.new(0, 0, 40))
				world:Add(ALLY, 1, STATE.KidGround, allyFeet)
				world.Ground = ground
				world.Model:Submit(ME, allyRequest(ALLY))
				world:Advance(CONFIG.ChargeTime + 0.001)
				t.expect(world:EventsOf(ME, "Launch")[1].Event.To).toEqual(allyFeet)
			end
		end)
	end)

	t.describe("cancellation", function()
		t.it("death during the charge cancels the jump and leaves the jumper dead (Q6)", function()
			world.Model:Submit(ME, allyRequest(ALLY))
			world:Advance(0.3)
			world:ForceState(ME, STATE.Dead)
			t.expect(world.Model:IsJumping(ME)).toBe(false)
			t.expect(world.Combatants[ME].State).toBe(STATE.Dead)
			t.expect(#world.Ended[ME]).toBe(1)
			local cancel = world:EventsOf(ME, "Cancel")
			t.expect(#cancel).toBe(1)
			t.expect(cancel[1].OnlyTo).toBeNil()
			world:Advance(2)
			t.expect(#world:EventsOf(ME, "Launch")).toBe(0)
			t.expect(world.Combatants[ME].State).toBe(STATE.Dead)
		end)

		t.it("a kill during the flight ends it too (no stale jump state while dead)", function()
			world.Model:Submit(ME, spawnRequest())
			world:Advance(CONFIG.ChargeTime + 0.5)
			world:ForceState(ME, STATE.Dead)
			t.expect(world.Model:IsJumping(ME)).toBe(false)
			world:Advance(3)
			t.expect(#world:EventsOf(ME, "Land")).toBe(0)
			t.expect(#world.Paints).toBe(0)
		end)

		t.it("a teammate who dies during the charge cancels the jump when the charge ends (INKWAVE)", function()
			world.Combatants[ME].State = STATE.SquidSwimming
			world.Model:Submit(ME, allyRequest(ALLY))
			world:Advance(0.2)
			world:ForceState(ALLY, STATE.Dead)
			t.expect(world.Model:IsJumping(ME)).toBe(true) -- still charging (checked at the end)
			world:Advance(CONFIG.ChargeTime)
			t.expect(world.Model:IsJumping(ME)).toBe(false)
			t.expect(world.Combatants[ME].State).toBe(STATE.SquidSwimming) -- back where it started
			t.expect(#world:EventsOf(ME, "Launch")).toBe(0)
			t.expect(#world:EventsOf(ME, "Cancel")).toBe(1)
		end)

		t.it("a teammate who disconnects during the charge cancels it the same way", function()
			world.Model:Submit(ME, allyRequest(ALLY))
			world:Advance(0.2)
			world:Remove(ALLY)
			world:Advance(CONFIG.ChargeTime)
			t.expect(world.Model:IsJumping(ME)).toBe(false)
			t.expect(world.Combatants[ME].State).toBe(STATE.KidGround)
		end)

		t.it("a jumper whose combatant is removed mid-flight is released and forgotten", function()
			world.Model:Submit(ME, spawnRequest())
			world:Advance(CONFIG.ChargeTime + 0.4)
			world.Model:OnCombatantRemoving(ME)
			t.expect(world.Model:IsJumping(ME)).toBe(false)
			t.expect(#world.Ended[ME]).toBe(1)
			t.expect(#world:EventsOf(ME, "Cancel")).toBe(1)
		end)

		t.it("controls locked by the match cancel charges (back to control) and flights (drop, not invulnerable)", function()
			world.Model:Submit(ME, spawnRequest())
			world.Model:Submit(ALLY, spawnRequest())
			world:Advance(CONFIG.ChargeTime + 0.3)
			world.Model:Submit(ALLY2, spawnRequest())
			world:Advance(0.1)
			t.expect(world.Combatants[ME].State).toBe(STATE.SuperJumpTravel)
			t.expect(world.Combatants[ALLY2].State).toBe(STATE.SuperJumpCharge)
			world.Model:CancelAll("ControlsLocked")
			t.expect(world.Combatants[ME].State).toBe(STATE.KidAir)
			t.expect(world.Combatants[ME].Modifiers[INVULNERABLE]).toBeNil()
			local ended = world.Ended[ME][1]
			t.expect(ended.Feet).toBeNil() -- released where it is
			t.expect(world.Combatants[ALLY2].State).toBe(STATE.SquidSwimming)
			t.expect(world.Model:IsJumping(ME) or world.Model:IsJumping(ALLY) or world.Model:IsJumping(ALLY2)).toBe(false)
		end)

		t.it("refuses a player cancel (INKWAVE has none) unless the config allows it", function()
			world.Model:Submit(ME, spawnRequest())
			local ok, reason = world.Model:PlayerCancel(ME)
			t.expect(CONFIG.AllowPlayerCancel).toBe(false)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe(R.CancelNotAllowed)
			t.expect(world.Model:IsJumping(ME)).toBe(true)
		end)

		t.it("Cancel() from the server ends a charge and restores the state", function()
			world.Model:Submit(ME, spawnRequest())
			world.Model:Cancel(ME, "Test")
			t.expect(world.Combatants[ME].State).toBe(STATE.KidGround)
			t.expect(#world:EventsOf(ME, "Cancel")).toBe(1)
			world.Model:Cancel(ME, "Twice") -- idempotent
			t.expect(#world:EventsOf(ME, "Cancel")).toBe(1)
		end)

		t.it("a body the server cannot take refuses the jump and restores the state", function()
			world.NoBody[ME] = true
			local ok, reason = world.Model:Submit(ME, spawnRequest())
			t.expect(ok).toBe(false)
			t.expect(reason).toBe(R.NoCharacter)
			t.expect(world.Combatants[ME].State).toBe(STATE.KidGround)
			t.expect(world.Model:IsJumping(ME)).toBe(false)
		end)

		t.it("a removed character during the charge restores control", function()
			world.Model:Submit(ME, spawnRequest())
			world.Model:OnCharacterRemoving(ME)
			t.expect(world.Model:IsJumping(ME)).toBe(false)
			t.expect(world.Combatants[ME].State).toBe(STATE.KidGround)
		end)
	end)

	t.describe("respawn plans (RespawnRules.SuperJumpOnRespawn)", function()
		t.beforeEach(function()
			world.PlansAllowed = true
			world.Combatants[ME].State = STATE.Dead
		end)

		t.it("stores a plan to a living teammate while splatted, never to the spawn pad", function()
			local ok, reason = world.Model:Submit(ME, allyRequest(ALLY))
			t.expect(ok).toBe(true)
			t.expect(reason).toBe(R.Planned)
			t.expect(world.Model:GetPlanTarget(ME)).toBe(ALLY)
			t.expect(#world.Events).toBe(0) -- nothing public: enemies must not learn about a plan
			t.expect(select(2, world.Model:Submit(ME, spawnRequest()))).toBe(R.PlanNeedsTeammate)
			t.expect(select(2, world.Model:Submit(ME, allyRequest(ENEMY)))).toBe(R.NotTeammate)
		end)

		t.it("launches after the respawn once the jumper stands in a state that may super jump", function()
			world.Model:Submit(ME, allyRequest(ALLY))
			world:Advance(1)
			t.expect(world.Model:IsJumping(ME)).toBe(false)
			world:ForceState(ME, STATE.Respawning)
			world:ForceState(ME, STATE.KidAir)
			world.Model:OnRespawned(ME)
			world:Advance(0.5)
			t.expect(world.Model:IsJumping(ME)).toBe(false) -- still dropping
			world:ForceState(ME, STATE.KidGround)
			world:Advance(0.05)
			t.expect(world.Model:IsJumping(ME)).toBe(true)
			t.expect(world.Model:HasPlan(ME)).toBe(false)
			world:Advance(CONFIG.ChargeTime + 2)
			t.expect(#world:EventsOf(ME, "Land")).toBe(1)
		end)

		t.it("drops the plan with a private note when the target dies first", function()
			world.Model:Submit(ME, allyRequest(ALLY))
			world:ForceState(ALLY, STATE.Dead)
			world:Advance(0.1)
			t.expect(world.Model:HasPlan(ME)).toBe(false)
			local cancel = world:EventsOf(ME, "Cancel")
			t.expect(#cancel).toBe(1)
			t.expect(cancel[1].OnlyTo).toBe(ME)
		end)

		t.it("drops the plan when its target leaves, and expires it after the respawn window", function()
			world.Model:Submit(ME, allyRequest(ALLY))
			world:Remove(ALLY)
			t.expect(world.Model:HasPlan(ME)).toBe(false)

			world:Add(ALLY, 1, STATE.KidGround, Vector3.new(30, 0, -20))
			world.Model:Submit(ME, allyRequest(ALLY))
			world:ForceState(ME, STATE.Respawning)
			world:ForceState(ME, STATE.KidAir)
			world.Model:OnRespawned(ME)
			world:Advance(CONFIG.RespawnPlanWindow + 0.2)
			t.expect(world.Model:HasPlan(ME)).toBe(false)
			t.expect(world.Model:IsJumping(ME)).toBe(false)
		end)

		t.it("refuses plans when the mode does not allow them", function()
			world.PlansAllowed = false
			t.expect(select(2, world.Model:Submit(ME, allyRequest(ALLY)))).toBe(R.PlansDisabled)
		end)

		-- Chat 28: a momentarily untrusted target is waited for (within the window), not dropped
		t.it("waits for a target MovementValidationService distrusts, then launches once it is trusted", function()
			local distrusted = true
			world.Env.IsTrusted = function(id: number): boolean
				return not (id == ALLY and distrusted)
			end
			t.expect((world.Model:Submit(ME, allyRequest(ALLY)))).toBe(true) -- stored while splatted
			world:ForceState(ME, STATE.Respawning)
			world:ForceState(ME, STATE.KidGround)
			world.Model:OnRespawned(ME)
			world:Advance(0.3)
			t.expect(world.Model:HasPlan(ME)).toBe(true)
			t.expect(world.Model:IsJumping(ME)).toBe(false)
			distrusted = false
			world:Advance(0.05)
			t.expect(world.Model:IsJumping(ME)).toBe(true)
		end)

		t.it("says why a dropped plan was cancelled (Reason on the private Cancel)", function()
			world.Model:Submit(ME, allyRequest(ALLY))
			world:ForceState(ALLY, STATE.Dead)
			world:Advance(0.1)
			local cancel = world:EventsOf(ME, "Cancel")
			t.expect(#cancel).toBe(1)
			t.expect(cancel[1].Event.Reason).toBe(R.PlanTargetLost)
		end)
	end)

	-- Chat 28: security J1 (landing on a teleporting teammate) and the event fields for the map
	t.describe("trust and event details", function()
		t.it("refuses a teammate whose position is not trusted and never lists it as a target", function()
			world.Env.IsTrusted = function(id: number): boolean
				return id ~= ALLY
			end
			local ok, reason = world.Model:Submit(ME, allyRequest(ALLY))
			t.expect(ok).toBe(false)
			t.expect(reason).toBe(R.TargetUntrusted)
			t.expect(SuperJumpModel.IsSuspicious(reason)).toBe(false) -- the jumper did nothing wrong
			for _, target in world.Model:GetTargets(ME) do
				t.expect(target.CombatantId ~= ALLY).toBe(true)
			end
			t.expect((world.Model:Submit(ME, allyRequest(ALLY2)))).toBe(true) -- trusted teammates still work
		end)

		t.it("cancels at the end of the charge when the teammate turned untrusted (no flight to a forged spot)", function()
			local distrusted = false
			world.Env.IsTrusted = function(id: number): boolean
				return not (id == ALLY and distrusted)
			end
			t.expect((world.Model:Submit(ME, allyRequest(ALLY)))).toBe(true)
			world:Advance(0.2)
			distrusted = true
			world.Combatants[ALLY].Feet = Vector3.new(500, 80, 500) -- the teleported (forged) spot
			world:Advance(CONFIG.ChargeTime)
			t.expect(world.Model:IsJumping(ME)).toBe(false)
			t.expect(#world:EventsOf(ME, "Launch")).toBe(0)
			local cancel = world:EventsOf(ME, "Cancel")
			t.expect(#cancel).toBe(1)
			t.expect(cancel[1].Event.Reason).toBe(R.TargetUntrusted)
			t.expect(world.Combatants[ME].State).toBe(STATE.KidGround)
		end)

		t.it("names the teammate on Charge / Launch and the reason on Cancel", function()
			t.expect((world.Model:Submit(ME, allyRequest(ALLY)))).toBe(true)
			t.expect(world:EventsOf(ME, "Charge")[1].Event.TargetCombatantId).toBe(ALLY)
			world:Advance(CONFIG.ChargeTime + 0.05)
			t.expect(world:EventsOf(ME, "Launch")[1].Event.TargetCombatantId).toBe(ALLY)
			t.expect((world.Model:Submit(ALLY2, spawnRequest()))).toBe(true)
			t.expect(world:EventsOf(ALLY2, "Charge")[1].Event.TargetCombatantId).toBeNil()
			world.Model:Cancel(ALLY2, "Test")
			t.expect(world:EventsOf(ALLY2, "Cancel")[1].Event.Reason).toBe("Test")
			world.Model:NotifyRefused(ENEMY, R.NotTeammate)
			local refused = world:EventsOf(ENEMY, "Cancel")[1]
			t.expect(refused.OnlyTo).toBe(ENEMY)
			t.expect(refused.Event.Reason).toBe(R.NotTeammate)
		end)
	end)
end
