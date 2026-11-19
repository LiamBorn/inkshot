--!strict
--[[
	QA/Integration/ActionEdges — edge cases of actions in flight, on the LIVE services with real bots
	(playtest, Server datamodel, through the DevBridge):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "QA/Integration/ActionEdges" })

	  * a splat during the Super Jump FLIGHT cancels the jump (Q6) and the jumper respawns healthy;
	  * a jumper who leaves mid-flight leaves no session and no model behind;
	  * a teammate target who leaves during the charge cancels the jump at the end of the charge;
	  * a Tidal Slam user splatted mid-leap: the special ends and the respawn is normal;
	  * an Ink Tempest whose thrower leaves while it rains ends or rains on without errors;
	  * an empty tank (+ empty magazine, wave H) refuses shots, reloads and bombs without going negative; the tank never overfills and
	    refills again.
	Every case also asserts that no server error was logged meanwhile. Runs in the lobby (no match).
	The Studio player only watches. Skipped outside a running playtest.
	Owner: Chat 26 (QA).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Arena = require(script.Parent.Parent.Support.Arena)
local QaKit = require(script.Parent.Parent.Support.QaKit)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local STATE = CharacterState.Id

local ALLOWED_LOG: { string } = {} -- every warning in the window is reviewed (Log:Error prints warnings)

-- The walkable top of the loaded map under (x, z).
local function groundAt(x: number, z: number): Vector3
	local map = Workspace:FindFirstChild(Keys.Instances.ActiveMap)
	assert(map ~= nil, "no ActiveMap")
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { map }
	local hit = Workspace:Raycast(Vector3.new(x, 120, z), Vector3.new(0, -400, 0), params)
	assert(hit ~= nil, string.format("no ground under (%g, %g)", x, z))
	return hit.Position
end

return function(t: TestKit.Context)
	if not QaKit.live() then
		t.skip("action edge cases (needs a running playtest)", function() end)
		return
	end

	local arena = Arena.new()
	local S = arena.S
	local capture: QaKit.LogCapture? = nil

	t.beforeEach(function()
		arena:Begin(1)
		capture = QaKit.captureLog()
	end)

	t.afterEach(function()
		arena:Cleanup()
		if capture ~= nil then
			capture:Stop()
			capture = nil
		end
	end)

	local function expectNoErrors()
		local active = capture :: QaKit.LogCapture
		t.expect(active:Problems(ALLOWED_LOG)).toEqual({})
	end

	local function waitState(id: number, state: number, timeout: number): boolean
		return QaKit.waitFor(function(): boolean
			return S.CharacterService:GetState(id) == state
		end, timeout)
	end

	t.it("a splat during the Super Jump flight cancels the jump; the jumper respawns healthy", function()
		local mate = arena:SpawnBot("QaJumpMate", 1, groundAt(12, 30))
		local jumper = arena:SpawnBot("QaJumper", 1, groundAt(-12, -30))
		local landed = false
		local connection = S.SuperJumpService.Landed:Connect(function(id: number)
			if id == jumper then
				landed = true
			end
		end)
		local ok, reason = arena:SuperJump(jumper, "Combatant", mate)
		t.expect(if ok then "ok" else tostring(reason)).toBe("ok")
		t.expect(waitState(jumper, STATE.SuperJumpTravel, 3)).toBe(true)
		task.wait(0.3) -- well into the flight
		S.DamageService:Kill(jumper, "Environment", nil)
		t.expect(QaKit.waitFor(function(): boolean
			return not S.SuperJumpService:IsJumping(jumper)
		end, 1)).toBe(true)
		t.expect(S.DamageService:IsAlive(jumper)).toBe(false)
		-- The respawn gives a normal, controllable body.
		t.expect(arena:WaitAlive(jumper, 6)).toBe(true)
		task.wait(0.5)
		connection:Disconnect()
		local state = S.CharacterService:GetState(jumper)
		t.expect(state ~= STATE.SuperJumpCharge and state ~= STATE.SuperJumpTravel).toBe(true)
		t.expect(S.CharacterService:HasModifier(jumper, "Invulnerable")).toBe(false)
		t.expect(landed).toBe(false)
		t.expect(QaKit.recordProblems(jumper)).toEqual({})
		expectNoErrors()
	end)

	t.it("a jumper who leaves mid-flight leaves no session and no model behind", function()
		local mate = arena:SpawnBot("QaJumpMate2", 2, groundAt(12, 30))
		local jumper = arena:SpawnBot("QaLeaverJumper", 2, groundAt(-12, -30))
		local model = S.CharacterService:GetCharacter(jumper)
		local ok = arena:SuperJump(jumper, "Combatant", mate)
		t.expect(ok).toBe(true)
		t.expect(waitState(jumper, STATE.SuperJumpTravel, 3)).toBe(true)
		task.wait(0.2)
		arena:Remove(jumper)
		task.wait(0.3)
		t.expect(S.CharacterService:GetCombatant(jumper)).toBeNil()
		t.expect(S.SuperJumpService:GetJump(jumper)).toBeNil()
		t.expect(model == nil or model.Parent == nil).toBe(true)
		local records = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
		t.expect(records ~= nil and records:FindFirstChild(tostring(jumper)) ~= nil).toBe(false)
		expectNoErrors()
	end)

	t.it("a teammate target who leaves during the charge cancels the jump at the end of the charge", function()
		local mate = arena:SpawnBot("QaVanishingMate", 1, groundAt(20, 20))
		local jumper = arena:SpawnBot("QaChargeJumper", 1, groundAt(-20, -20))
		local ok = arena:SuperJump(jumper, "Combatant", mate)
		t.expect(ok).toBe(true)
		t.expect(S.CharacterService:GetState(jumper)).toBe(STATE.SuperJumpCharge)
		arena:Remove(mate)
		t.expect(QaKit.waitFor(function(): boolean
			return not S.SuperJumpService:IsJumping(jumper)
		end, 2)).toBe(true)
		local state = S.CharacterService:GetState(jumper)
		t.expect(CharacterState.GetInfo(state).Alive).toBe(true)
		t.expect(state ~= STATE.SuperJumpCharge and state ~= STATE.SuperJumpTravel).toBe(true)
		expectNoErrors()
	end)

	t.it("a Tidal Slam user splatted mid-leap: the special ends and the respawn is normal", function()
		local slammer = arena:SpawnBot("QaSlammer", 1, groundAt(-24, 8))
		S.SpecialService:SetCharge(slammer, 1)
		local ok, reason = arena:UseSpecial(slammer, "TidalSlam")
		t.expect(if ok then "ok" else tostring(reason)).toBe("ok")
		t.expect(S.SpecialService:GetActive(slammer)).never.toBeNil()
		task.wait(0.25) -- rising
		S.DamageService:Kill(slammer, "Environment", nil)
		t.expect(QaKit.waitFor(function(): boolean
			return S.SpecialService:GetActive(slammer) == nil
		end, 1)).toBe(true)
		t.expect(arena:WaitAlive(slammer, 6)).toBe(true)
		task.wait(0.4)
		local state = S.CharacterService:GetState(slammer)
		t.expect(state ~= STATE.SpecialLocked).toBe(true)
		t.expect(S.CharacterService:HasModifier(slammer, "Armored")).toBe(false)
		local root = S.CharacterService:GetRootPart(slammer) :: BasePart
		t.expect(root.Anchored).toBe(false)
		t.expect(QaKit.recordProblems(slammer)).toEqual({})
		expectNoErrors()
	end)

	t.it("an Ink Tempest whose thrower leaves while it rains ends or rains on without errors", function()
		local victimFeet = groundAt(30, -10)
		local throwerFeet = groundAt(30, -40)
		local thrower = arena:SpawnBot("QaTempestThrower", 1, throwerFeet)
		local victim = arena:SpawnBot("QaTempestVictim", 2, victimFeet)
		-- Ink Tempest comes with the Ink Shotgun kit (the default InkAK kit carries Tidal Slam).
		t.expect(S.WeaponService:Equip(thrower, { WeaponId = "InkShotgun", SubWeaponId = "InkGrenade", SpecialId = "InkTempest" })).toBe(true)
		S.SpecialService:SetCharge(thrower, 1)
		local aim = ((victimFeet - throwerFeet) * Vector3.new(1, 0, 1)).Unit + Vector3.new(0, 0.6, 0)
		local ok, reason = arena:UseSpecial(thrower, "InkTempest", { AimDirection = aim.Unit })
		t.expect(if ok then "ok" else tostring(reason)).toBe("ok")
		local function ownStorm(): any
			for _, storm in S.SpecialService:GetStorms() do
				if storm.OwnerId == thrower then
					return storm
				end
			end
			return nil
		end
		t.expect(QaKit.waitFor(function(): boolean
			local storm = ownStorm()
			return storm ~= nil and storm.Phase ~= "Canister"
		end, 4)).toBe(true)
		arena:Remove(thrower)
		-- Whatever the rule (the cloud stays or goes), nothing may break for the victim under it.
		t.expect(QaKit.waitFor(function(): boolean
			return ownStorm() == nil
		end, 9)).toBe(true)
		t.expect(QaKit.recordProblems(victim)).toEqual({})
		expectNoErrors()
	end)

	t.it("an empty tank refuses shots and bombs without going negative; it never overfills and refills", function()
		local id = arena:SpawnBot("QaInkBot", 2, groundAt(-30, 30))
		local character = S.CharacterService
		local weapons = S.WeaponService
		t.expect(character:TryConsumeInk(id, character:GetInk(id))).toBe(true)
		t.expect(character:GetInk(id)).toBe(0)
		local forward = Vector3.new(0, 0, -1)
		-- (integrator, wave H / Chat 32) shots come from the magazine and the tank only feeds reloads: an
		-- empty tank alone no longer refuses a shot, so the magazine is emptied too; then the shot AND the
		-- reload (drawn from the empty tank) are refused.
		weapons:_SetAmmo(id, 0)
		t.expect((weapons:GetAmmo(id))).toBe(0)
		local fired = arena:Fire(id, forward)
		t.expect(fired).toBe(false)
		local reloaded, reloadReason = weapons:SubmitReload(id, {
			Seq = 1,
			Slot = weapons:GetActiveSlot(id),
			ClientTime = workspace:GetServerTimeNow(),
		})
		t.expect(reloaded).toBe(false)
		t.expect(reloadReason).toBe("NoInk")
		local thrown = arena:Throw(id, (forward + Vector3.new(0, 0.5, 0)).Unit)
		t.expect(thrown).toBe(false)
		t.expect(character:TryConsumeInk(id, 1)).toBe(false)
		t.expect(character:GetInk(id) >= 0).toBe(true)
		character:AddInk(id, 1e9)
		local maxInk = ReplicatedStorage[Keys.Instances.CombatantsFolder][tostring(id)]:GetAttribute("MaxInk")
		t.expect(character:GetInk(id) <= maxInk).toBe(true)
		t.expect(character:TryConsumeInk(id, maxInk + 1)).toBe(false)
		t.expect(character:GetInk(id) <= maxInk).toBe(true)
		-- Drained again, a standing kid refills after the delay.
		character:TryConsumeInk(id, character:GetInk(id))
		t.expect(QaKit.waitFor(function(): boolean
			return character:GetInk(id) > 1
		end, 4)).toBe(true)
		t.expect(QaKit.recordProblems(id)).toEqual({})
		expectNoErrors()
	end)
end
