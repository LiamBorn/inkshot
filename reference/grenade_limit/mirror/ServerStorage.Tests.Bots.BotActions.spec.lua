--!strict
-- BotActions: a bot's sub weapon, special and super jump requests have exactly the shapes of Chat 11's
-- "Bots — example requests" and Chat 13's jump request (fake services record them): throw Origin =
-- BombService:GetThrowOrigin, a solved aim, Seq streams that follow the server's, Ink Tempest aims
-- solved to the target, Tidal Slam steering with the client's send rules, combatant-only jump targets.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local SpecialConfig = require(ReplicatedStorage.Shared.Config.SpecialConfig)
local SubWeaponConfig = require(ReplicatedStorage.Shared.Config.SubWeaponConfig)
local ThrowMath = require(ReplicatedStorage.Shared.Weapons.Subs.ThrowMath)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Bots = ServerScriptService:WaitForChild("Server"):WaitForChild("Bots")
local BotActions = (require :: any)(Bots:WaitForChild("BotActions"))
local BombAim = (require :: any)(Bots:WaitForChild("BombAim"))

local FRAMEWORK = SpecialConfig.Framework

local function services()
	local log: { { Kind: string, Id: number, Request: any } } = {}
	local state = { Now = 500, ThrowSeq = 0, UseSeq = 0, Ready = true, Active = nil :: string?, Reject = nil :: string? }
	local function record(kind: string, id: number, request: any): (boolean, string?)
		table.insert(log, { Kind = kind, Id = id, Request = request })
		if state.Reject ~= nil then
			return false, state.Reject
		end
		return true, nil
	end
	local fake = {
		BombService = {
			GetThrowOrigin = function(_self: any, _id: number, subWeaponId: string?): Vector3?
				return ThrowMath.SpawnOrigin(Vector3.new(0, 0, 0), SubWeaponConfig.Subs[subWeaponId or "InkGrenade"].Throw)
			end,
			GetThrowSequence = function(_self: any, _id: number): number
				return state.ThrowSeq
			end,
			SubmitThrow = function(_self: any, id: number, request: any): (boolean, string?)
				return record("Throw", id, request)
			end,
		},
		SpecialService = {
			IsReady = function(_self: any, _id: number): boolean
				return state.Ready
			end,
			GetActive = function(_self: any, _id: number): string?
				return state.Active
			end,
			GetUseSequence = function(_self: any, _id: number): number
				return state.UseSeq
			end,
			SubmitUse = function(_self: any, id: number, request: any): (boolean, string?)
				return record("Use", id, request)
			end,
			SubmitAction = function(_self: any, id: number, request: any): (boolean, string?)
				return record("Action", id, request)
			end,
		},
		SuperJumpService = {
			GetTargets = function(_self: any, _id: number): { any }
				return {
					{ Kind = "Spawn" },
					{ Kind = "Combatant", CombatantId = 7 },
					{ Kind = "Combatant", CombatantId = 9 },
				}
			end,
			SubmitJump = function(_self: any, id: number, request: any): (boolean, string?)
				return record("Jump", id, request)
			end,
		},
		ServerNow = function(): number
			return state.Now
		end,
	}
	return fake, log, state
end

return function(t: TestKit.Context)
	t.it("throws with Origin = GetThrowOrigin, a solved aim and a Seq that follows the server's", function()
		local fake, log, state = services()
		local actions = BotActions.new(fake)
		local target = Vector3.new(0, 0, -34)
		t.expect(BotActions.ThrowBomb(actions, 3, "InkGrenade", target, Vector3.zero)).toBe(true)
		local request = log[1].Request
		local bomb = SubWeaponConfig.Subs.InkGrenade
		local origin = ThrowMath.SpawnOrigin(Vector3.zero, bomb.Throw)
		t.expect(log[1].Kind).toBe("Throw")
		t.expect(request.Seq).toBe(1)
		t.expect(request.SubWeaponId).toBe("InkGrenade")
		t.expect(request.Origin).toEqual(origin)
		t.expect(request.ClientTime).toBe(500)
		local framework = SubWeaponConfig.Framework
		local expected = BombAim.SolveBomb(origin, target, bomb, Vector3.zero, framework.MaxInheritSpeed, framework.SimulationStep)
		t.expect((request.Direction - expected).Magnitude < 1e-6).toBe(true)
		-- The server's count moved on (another source): the next Seq follows it.
		state.ThrowSeq = 5
		BotActions.ThrowBomb(actions, 3, "InkGrenade", target, Vector3.zero)
		t.expect(log[2].Request.Seq).toBe(6)
		BotActions.ThrowBomb(actions, 3, "InkGrenade", target, Vector3.zero)
		t.expect(log[3].Request.Seq).toBe(7)
		-- Rejections are counted per reason; unknown subs send nothing.
		state.Reject = "NoInk"
		t.expect(BotActions.ThrowBomb(actions, 3, "InkGrenade", target, Vector3.zero)).toBe(false)
		t.expect(actions.Stats.Rejected["Bomb:NoInk"]).toBe(1)
		t.expect(BotActions.ThrowBomb(actions, 3, "NoSuchSub", target, Vector3.zero)).toBe(false)
		t.expect(#log).toBe(4)
		t.expect(actions.Stats.Bombs).toBe(3)
	end)

	t.it("uses a ready special with the request shape of the handoff; the Ink Tempest aim is solved", function()
		local fake, log, state = services()
		local actions = BotActions.new(fake)
		t.expect(BotActions.SpecialReady(actions, 4)).toBe(true)
		state.UseSeq = 2
		local aim = Vector3.new(0, 0, -1)
		BotActions.UseSpecial(actions, 4, "TidalSlam", BotActions.SpecialAim("TidalSlam", aim, Vector3.new(0, 0, -10), Vector3.zero, Vector3.zero))
		local use = log[1].Request
		t.expect(use.Seq).toBe(3)
		t.expect(use.SpecialId).toBe("TidalSlam")
		t.expect(use.AimDirection).toEqual(aim) -- not a thrown special: the aim as is
		t.expect(use.ClientTime).toBe(500)
		-- Ink Tempest: the canister is thrown at the target (feet + SpawnHeight, CanisterLifetime).
		local tempest = SpecialConfig.Specials.InkTempest
		local target = Vector3.new(30, 0, 0)
		local direction = BotActions.SpecialAim("InkTempest", aim, target, Vector3.zero, Vector3.zero)
		local expected = BombAim.Solve(ThrowMath.SpawnOrigin(Vector3.zero, tempest.Throw), target, tempest.Throw, tempest.Gravity, Vector3.zero, FRAMEWORK.MaxInheritSpeed, tempest.CanisterLifetime)
		t.expect((direction - expected).Magnitude < 1e-6).toBe(true)
		t.expect(direction.X > 0.5).toBe(true)
		BotActions.UseSpecial(actions, 4, "InkTempest", direction)
		t.expect(log[2].Request.Seq).toBe(4)
		t.expect(BotActions.SpecialAim("InkTempest", aim, nil, nil, nil)).toEqual(aim) -- no target: the aim
	end)

	t.it("steers a Tidal Slam like the client: SteerSendInterval, SteerMinDelta, horizontal and |v| <= 1", function()
		local fake, log = services()
		local actions = BotActions.new(fake)
		BotActions.Steer(actions, 4, "TidalSlam", Vector3.new(2, 5, 0), 10)
		local first = log[1].Request
		t.expect(first.Action).toBe("Steer")
		t.expect(first.SpecialId).toBe("TidalSlam")
		t.expect(first.Seq).toBe(1)
		t.expect(first.AimDirection).toEqual(Vector3.new(1, 0, 0))
		-- Too soon: nothing.
		BotActions.Steer(actions, 4, "TidalSlam", Vector3.new(0, 0, 1), 10 + FRAMEWORK.SteerSendInterval * 0.5)
		t.expect(#log).toBe(1)
		-- Later but the same vector: nothing.
		BotActions.Steer(actions, 4, "TidalSlam", Vector3.new(1, 0, 0.01), 10 + FRAMEWORK.SteerSendInterval + 0.01)
		t.expect(#log).toBe(1)
		-- Later and changed: sent with the next Seq.
		BotActions.Steer(actions, 4, "TidalSlam", Vector3.new(0, 0, 0.5), 10 + FRAMEWORK.SteerSendInterval + 0.02)
		t.expect(#log).toBe(2)
		t.expect(log[2].Request.Seq).toBe(2)
		t.expect(log[2].Request.AimDirection).toEqual(Vector3.new(0, 0, 0.5))
		t.expect(actions.Stats.Steers).toBe(2)
	end)

	t.it("super jumps only to combatant targets the service offers", function()
		local fake, log = services()
		local actions = BotActions.new(fake)
		local allowed = BotActions.SuperJumpTargets(actions, 4)
		t.expect(allowed[7]).toBe(true)
		t.expect(allowed[9]).toBe(true)
		t.expect(allowed[8]).toBe(nil)
		t.expect(BotActions.SuperJump(actions, 4, 9)).toBe(true)
		t.expect(log[1].Kind).toBe("Jump")
		t.expect(log[1].Request.TargetKind).toBe("Combatant")
		t.expect(log[1].Request.TargetCombatantId).toBe(9)
		BotActions.Forget(actions, 4)
		t.expect(actions.Stats.SuperJumps).toBe(1)
	end)
end
