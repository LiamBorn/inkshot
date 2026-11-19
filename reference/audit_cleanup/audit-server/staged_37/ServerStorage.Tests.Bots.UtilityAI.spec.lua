--!strict
-- UtilityAI: mode utilities reproduce INKWAVE's priorities (Retreat > Refill > Fight > Paint), the
-- rate-based retreat trigger, refill hysteresis, and the candidate scores used for goal sampling.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)
local FlagConfig = require(ServerScriptService.Server.Services.ObjectiveService.FlagConfig) -- (audit 2026-11-13, round 4: shared#37) server only
local SpecialConfig = require(ReplicatedStorage.Shared.Config.SpecialConfig)
local SubWeaponConfig = require(ReplicatedStorage.Shared.Config.SubWeaponConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Bots = ServerScriptService:WaitForChild("Server"):WaitForChild("Bots")
local UtilityAI = (require :: any)(Bots:WaitForChild("UtilityAI"))
local BotActions = (require :: any)(Bots:WaitForChild("BotActions"))
local BotMath = (require :: any)(Bots:WaitForChild("BotMath"))

local FRESH = BotConfig.Difficulties.Fresh
local MODES = BotConfig.Modes

local function context(overrides: { [string]: any }?): any
	local base = {
		Now = 0,
		Ink = 1,
		Health = 1,
		HasTarget = false,
		TargetVisible = false,
		LastDamageAge = math.huge,
		Melee = false,
	}
	local fields: { [string]: any } = overrides or {}
	for key, value in fields do
		(base :: any)[key] = value
	end
	return base
end

-- Runs Decide for `seconds` at 30 Hz with the same context; returns the final mode.
local function decideFor(state: any, ctx: any, seconds: number, rng: Random): string
	local mode = state.Mode
	for step = 1, math.floor(seconds * 30) do
		ctx.Now = step / 30
		mode = UtilityAI.Decide(state, ctx, FRESH, rng, 1 / 30)
	end
	return mode
end

return function(t: TestKit.Context)
	t.describe("mode utilities", function()
		t.it("paints when there is nothing else to do and fights a known target", function()
			local state = UtilityAI.newState(0)
			t.expect(UtilityAI.Best(UtilityAI.Score(state, context(), false))).toBe("Paint")
			local scores = UtilityAI.Score(state, context({ HasTarget = true, TargetVisible = true }), false)
			t.expect(scores.Fight > scores.Paint).toBe(true)
			t.expect(UtilityAI.Best(scores)).toBe("Fight")
		end)

		t.it("goes to refill below 12 % ink, but keeps duelling a visible target with ink left", function()
			local state = UtilityAI.newState(0)
			t.expect(UtilityAI.Best(UtilityAI.Score(state, context({ Ink = 0.1 }), false))).toBe("Refill")
			local duel = context({ Ink = 0.1, HasTarget = true, TargetVisible = true })
			t.expect(UtilityAI.Best(UtilityAI.Score(state, duel, false))).toBe("Fight")
			-- Out of ink even for the duel, or a roller: refill.
			local dry = context({ Ink = 0.04, HasTarget = true, TargetVisible = true })
			t.expect(UtilityAI.Best(UtilityAI.Score(state, dry, false))).toBe("Refill")
			local roller = context({ Ink = 0.1, HasTarget = true, TargetVisible = true, Melee = true })
			t.expect(UtilityAI.Best(UtilityAI.Score(state, roller, false))).toBe("Refill")
		end)

		t.it("keeps refilling until the drawn threshold (85-95 %) even with a target in view", function()
			local rng = Random.new(8)
			local state = UtilityAI.newState(0)
			local mode = UtilityAI.Decide(state, context({ Ink = 0.1 }), FRESH, rng, 1 / 30)
			t.expect(mode).toBe("Refill")
			t.expect(state.RefillUntil >= 0.85 and state.RefillUntil <= 0.95).toBe(true)
			local ctx = context({ Ink = 0.6, HasTarget = true, TargetVisible = true })
			t.expect((UtilityAI.Decide(state, ctx, FRESH, rng, 1 / 30))).toBe("Refill")
			ctx.Ink = state.RefillUntil + 0.001
			t.expect((UtilityAI.Decide(state, ctx, FRESH, rng, 1 / 30))).toBe("Fight")
		end)

		t.it("retreats from a losing duel at a rate scaled by (1 - risk tolerance), and comes back", function()
			local losing = context({ Health = 0.3, HasTarget = true, TargetVisible = true, LastDamageAge = 0.1 })
			t.expect(UtilityAI.RetreatCondition(losing)).toBe(true)
			t.expect(UtilityAI.RetreatCondition(context({ Health = 0.3, HasTarget = true, TargetVisible = true }))).toBe(false)
			t.expect(UtilityAI.RetreatCondition(context({ Health = 0.15, HasTarget = true, TargetVisible = true }))).toBe(true)
			t.expect(UtilityAI.RetreatCondition(context({ Health = 0.3, HasTarget = true, TargetVisible = true, LastDamageAge = 0.1, Melee = true }))).toBe(false)
			-- Rates: the retreat trigger converts INKWAVE's 0.6 * dt * 60 * fireDiscipline per frame.
			local chill = UtilityAI.RetreatRate(BotConfig.Difficulties.Chill)
			local fierce = UtilityAI.RetreatRate(BotConfig.Difficulties.Fierce)
			t.expect(fierce > chill).toBe(true)
			t.expect(UtilityAI.RetreatRate(FRESH)).toBeCloseTo(BotMath.RateFromPerFrame(0.6 * 0.8), 1e-9)
			-- At that rate a hurt Fresh bot retreats within a few ticks.
			local rng = Random.new(1)
			local state = UtilityAI.newState(0)
			t.expect(decideFor(state, losing, 0.3, rng)).toBe("Retreat")
			t.expect(state.RetreatUntil >= MODES.RetreatDuration[1] and state.RetreatUntil <= MODES.RetreatDuration[2] + 0.3).toBe(true)
			-- Healed above 85 %: back to the fight.
			local healed = context({ Health = 0.9, HasTarget = true, TargetVisible = true })
			healed.Now = 1
			t.expect((UtilityAI.Decide(state, healed, FRESH, rng, 1 / 30))).toBe("Fight")
		end)

		t.it("ends a retreat when its time runs out, or at 60 % without a target", function()
			local rng = Random.new(2)
			local state = UtilityAI.newState(0)
			state.Mode = "Retreat"
			state.RetreatUntil = 5
			local hurt = context({ Health = 0.5, HasTarget = true, TargetVisible = true, Now = 1 })
			t.expect((UtilityAI.Decide(state, hurt, FRESH, rng, 1 / 30))).toBe("Retreat")
			local alone = context({ Health = 0.65, Now = 2 })
			t.expect((UtilityAI.Decide(state, alone, FRESH, rng, 1 / 30))).toBe("Paint")
			state.Mode = "Retreat"
			local late = context({ Health = 0.4, HasTarget = true, TargetVisible = true, Now = 6 })
			t.expect((UtilityAI.Decide(state, late, FRESH, rng, 1 / 30))).toBe("Fight")
		end)
	end)

	t.describe("mode objectives (Capture the Flag)", function()
		local function flag(teamId: number, status: string, carrier: number?): any
			local home = Vector3.new(0, 0, if teamId == 1 then -70 else 70)
			return {
				Id = "Flag" .. teamId,
				Kind = "Flag",
				TeamId = teamId,
				Status = status,
				Position = if status == "Home" then home else Vector3.new(10, 0, 5),
				HomePosition = home,
				CarrierId = carrier,
			}
		end

		t.it("carries the enemy flag home, returns the own dropped flag, hunts its carrier", function()
			local carry = UtilityAI.FlagObjective({ flag(1, "Home"), flag(2, "Carried", 7) }, 7, 1, false)
			t.expect(carry.Kind).toBe("Carry")
			t.expect(carry.Carrying).toBe(true)
			t.expect(carry.Target).toEqual(Vector3.new(0, 0, -70))
			t.expect(carry.Waiting).toBe(false)
			-- (2026-10-11) the own flag away (carried or dropped): the carrier still scores at its stand, so it
			-- runs straight home (RequireOwnFlagHome = false)
			local away = UtilityAI.FlagObjective({ flag(1, "Carried", 3), flag(2, "Carried", 7) }, 7, 1, false, false)
			t.expect(away.Kind).toBe("Carry")
			t.expect(away.Target).toEqual(Vector3.new(0, 0, -70))
			t.expect(away.Waiting).toBe(false)
			local dropped = UtilityAI.FlagObjective({ flag(1, "Dropped"), flag(2, "Carried", 7) }, 7, 1, true, false)
			t.expect(dropped.Kind).toBe("Carry")
			t.expect(dropped.Waiting).toBe(false)
			-- without the argument it follows FlagConfig.RequireOwnFlagHome (what BotBrain passes)
			local default = UtilityAI.FlagObjective({ flag(1, "Carried", 3), flag(2, "Carried", 7) }, 7, 1, false)
			t.expect(default.Waiting).toBe(FlagConfig.RequireOwnFlagHome)
			-- (Chat 45, classic rule RequireOwnFlagHome = true) the carrier cannot capture yet and waits (moving) near home
			local waiting = UtilityAI.FlagObjective({ flag(1, "Carried", 3), flag(2, "Carried", 7) }, 7, 1, false, true)
			t.expect(waiting.Kind).toBe("Carry")
			t.expect(waiting.Waiting).toBe(true)
			local back = UtilityAI.FlagObjective({ flag(1, "Dropped"), flag(2, "Home") }, 7, 1, false)
			t.expect(back.Kind).toBe("Return")
			t.expect(back.Target).toEqual(Vector3.new(10, 0, 5))
			local hunt = UtilityAI.FlagObjective({ flag(1, "Carried", 3), flag(2, "Home") }, 7, 1, false)
			t.expect(hunt.Kind).toBe("Hunt")
			-- (Chat 45) attackers leave that hunt to the defenders and keep attacking ...
			local pressing = UtilityAI.FlagObjective({ flag(1, "Carried", 3), flag(2, "Home") }, 7, 1, true)
			t.expect(pressing.Kind).toBe("Attack")
			-- ... except in a standoff (both flags out) under the classic rule: the carrier waits at home for its own flag
			local standoff = UtilityAI.FlagObjective({ flag(1, "Carried", 3), flag(2, "Carried", 8) }, 7, 1, true, true)
			t.expect(standoff.Kind).toBe("Hunt")
			-- (2026-10-11) without the wait the attackers escort their carrier to the stand; the defenders still hunt
			local escort = UtilityAI.FlagObjective({ flag(1, "Carried", 3), flag(2, "Carried", 8) }, 7, 1, true, false)
			t.expect(escort.Kind).toBe("Escort")
			local defender = UtilityAI.FlagObjective({ flag(1, "Carried", 3), flag(2, "Carried", 8) }, 7, 1, false, false)
			t.expect(defender.Kind).toBe("Hunt")
		end)

		t.it("sends attackers for the enemy flag or after its carrier; defenders keep painting", function()
			local attack = UtilityAI.FlagObjective({ flag(1, "Home"), flag(2, "Home") }, 7, 1, true)
			t.expect(attack.Kind).toBe("Attack")
			t.expect(attack.Target).toEqual(Vector3.new(0, 0, 70))
			local escort = UtilityAI.FlagObjective({ flag(1, "Home"), flag(2, "Carried", 8) }, 7, 1, true)
			t.expect(escort.Kind).toBe("Escort")
			t.expect(UtilityAI.FlagObjective({ flag(1, "Home"), flag(2, "Home") }, 7, 1, false)).toBeNil()
			t.expect(UtilityAI.FlagObjective({}, 7, 1, true)).toBeNil()
		end)

		t.it("ranks objectives among the modes: a carrier outranks refill, fights and retreats; attackers commit", function()
			-- (Chat 45, CTF tuning) a bot following an objective shoots visible enemies on the way (BotBrain), so
			-- attack / hunt / return outrank a fight; escorts still fight what they see; a hurt carrier runs home
			local state = UtilityAI.newState(0)
			local carrier = context({ Ink = 0.05, HasTarget = true, TargetVisible = true, Objective = BotConfig.Objectives.CarryUtility })
			t.expect(UtilityAI.Best(UtilityAI.Score(state, carrier, false))).toBe("Objective")
			t.expect(UtilityAI.Best(UtilityAI.Score(state, carrier, true))).toBe("Objective")
			local attacker = context({ HasTarget = true, TargetVisible = true, Objective = BotConfig.Objectives.AttackUtility })
			t.expect(UtilityAI.Best(UtilityAI.Score(state, attacker, false))).toBe("Objective")
			t.expect(UtilityAI.Best(UtilityAI.Score(state, attacker, true))).toBe("Retreat") -- a hurt attacker backs off
			local escort = context({ HasTarget = true, TargetVisible = true, Objective = BotConfig.Objectives.EscortUtility })
			t.expect(UtilityAI.Best(UtilityAI.Score(state, escort, false))).toBe("Fight")
			local calmEscort = context({ Objective = BotConfig.Objectives.EscortUtility })
			t.expect(UtilityAI.Best(UtilityAI.Score(state, calmEscort, false))).toBe("Objective")
			local lowInk = context({ Ink = 0.05, Objective = BotConfig.Objectives.AttackUtility })
			t.expect(UtilityAI.Best(UtilityAI.Score(state, lowInk, false))).toBe("Refill")
		end)
	end)

	t.describe("candidate scores", function()
		t.it("prefers unpainted and enemy turf, nearby, up the field, away from teammates' goals", function()
			local empty = { Own = 0, Enemy = 0, Empty = 1, Samples = 10 }
			local enemy = { Own = 0, Enemy = 1, Empty = 0, Samples = 10 }
			local mine = { Own = 1, Enemy = 0, Empty = 0, Samples = 10 }
			t.expect(UtilityAI.PaintGoalScore(enemy, 40, 0.5, 0, 0) > UtilityAI.PaintGoalScore(empty, 40, 0.5, 0, 0)).toBe(true)
			t.expect(UtilityAI.PaintGoalScore(empty, 40, 0.5, 0, 0) > UtilityAI.PaintGoalScore(mine, 40, 0.5, 0, 0)).toBe(true)
			t.expect(UtilityAI.PaintGoalScore(empty, 20, 0.5, 0, 0) > UtilityAI.PaintGoalScore(empty, 120, 0.5, 0, 0)).toBe(true)
			t.expect(UtilityAI.PaintGoalScore(empty, 40, 0.7, 0, 0) > UtilityAI.PaintGoalScore(empty, 40, 0.2, 0, 0)).toBe(true)
			-- Progress is capped at 0.8 (INKWAVE never rushes the enemy base).
			t.expect(UtilityAI.PaintGoalScore(empty, 40, 1, 0, 0)).toBeCloseTo(UtilityAI.PaintGoalScore(empty, 40, 0.8, 0, 0), 1e-9)
			t.expect(UtilityAI.PaintGoalScore(empty, 40, 0.5, 0, 1)).toBeCloseTo(UtilityAI.PaintGoalScore(empty, 40, 0.5, 0, 0) - 4, 1e-9)
			-- INKWAVE's formula in metres: 12 (empty + 1.25 enemy) - 0.18 d + 4 clamp(p) + 2.5 U.
			t.expect(UtilityAI.PaintGoalScore(empty, 40, 0.5, 1, 0)).toBeCloseTo(12 - 0.18 * 10 + 4 * 0.5 + 2.5, 1e-9)
		end)

		t.it("scores retreat points by own ink, distance gained, closeness and cover", function()
			local base = UtilityAI.RetreatPointScore(0.5, 8, 20, false)
			t.expect(UtilityAI.RetreatPointScore(1, 8, 20, false) > base).toBe(true)
			t.expect(UtilityAI.RetreatPointScore(0.5, 16, 20, false) > base).toBe(true)
			t.expect(UtilityAI.RetreatPointScore(0.5, 8, 40, false) < base).toBe(true)
			t.expect(UtilityAI.RetreatPointScore(0.5, 8, 20, true)).toBeCloseTo(base + 4, 1e-9)
		end)

		t.it("measures progress along the field between the pads", function()
			local own, enemy = Vector3.new(0, 0, -80), Vector3.new(0, 0, 80)
			t.expect(UtilityAI.Progress(own, own, enemy)).toBeCloseTo(0, 1e-9)
			t.expect(UtilityAI.Progress(Vector3.zero, own, enemy)).toBeCloseTo(0.5, 1e-9)
			t.expect(UtilityAI.Progress(enemy, own, enemy)).toBeCloseTo(1, 1e-9)
		end)

		t.it("gates bombs and specials with Chat 11's bot rules (range, ink) and the cooldown", function()
			local rules = BotActions.BombRules("InkGrenade")
			t.expect(rules).toBeTruthy()
			-- SubWeaponConfig.Subs.InkGrenade.Bots: 24-80 studs since 2026-10-10 (was INKWAVE 5-14 m), ink > 58 (cost 50 + 8).
			t.expect(rules.MinRange).toBe(SubWeaponConfig.Subs.InkGrenade.Bots.MinRange)
			t.expect(rules.MaxRange).toBe(SubWeaponConfig.Subs.InkGrenade.Bots.MaxRange)
			t.expect(rules.MinInk).toBe(SubWeaponConfig.Subs.InkGrenade.Bots.MinInk)
			t.expect(rules.InkCost).toBe(SubWeaponConfig.Subs.InkGrenade.InkCost)
			t.expect(UtilityAI.BombWindow(30, 90, rules, true)).toBe(true)
			t.expect(UtilityAI.BombWindow(10, 90, rules, true)).toBe(false) -- too close
			t.expect(UtilityAI.BombWindow(90, 90, rules, true)).toBe(false) -- too far
			t.expect(UtilityAI.BombWindow(30, rules.MinInk, rules, true)).toBe(false) -- ink at or below MinInk
			t.expect(UtilityAI.BombWindow(30, 90, rules, false)).toBe(false) -- cooldown
			t.expect(UtilityAI.BombWindow(30, 90, nil, true)).toBe(false) -- nothing to throw
			t.expect(BotActions.BombRules("NoSuchSub")).toBe(nil)
			-- SpecialConfig.Specials.<Id>.Bots.Range: Tidal Slam 9 (2026-11-03 balance; was 18), Ink Tempest 64.
			local slam = BotActions.SpecialRange("TidalSlam")
			local tempest = BotActions.SpecialRange("InkTempest")
			t.expect(slam).toBe(SpecialConfig.Specials.TidalSlam.Bots.Range)
			t.expect(tempest).toBe(SpecialConfig.Specials.InkTempest.Bots.Range)
			t.expect(UtilityAI.SpecialUseful(slam, slam - 1)).toBe(true)
			t.expect(UtilityAI.SpecialUseful(slam, 30)).toBe(false)
			t.expect(UtilityAI.SpecialUseful(tempest, 60)).toBe(true)
			t.expect(UtilityAI.SpecialUseful(BotActions.SpecialRange("Unknown"), 1)).toBe(false)
			-- Rates from INKWAVE's per-frame chances.
			t.expect(UtilityAI.BombRate(FRESH)).toBeCloseTo(BotMath.RateFromPerFrame(0.02 * 1.8), 1e-9)
			t.expect(UtilityAI.DodgeRate()).toBeCloseTo(BotMath.RateFromPerFrame(0.3), 1e-9)
			t.expect(UtilityAI.DualiesRollRate()).toBeCloseTo(BotMath.RateFromPerFrame(0.08), 1e-9)
			t.expect(UtilityAI.PaintSpecialRate()).toBeCloseTo(BotMath.RateFromPerFrame(0.01), 1e-9)
		end)
	end)
end
