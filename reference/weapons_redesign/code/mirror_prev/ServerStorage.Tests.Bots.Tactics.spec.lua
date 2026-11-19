--!strict
-- Tactics (Chat 45): mode tactics replace INKWAVE's Turf War positioning in Team Deathmatch / Capture the Flag —
-- the mode mapping, roam goal scores per mode (fakes: a straight field between two pads), the super jump pick
-- and the enemy spawn-zone rule (linger, leave, engagement).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Bots = ServerScriptService:WaitForChild("Server"):WaitForChild("Bots")
local Tactics = (require :: any)(Bots:WaitForChild("Tactics"))
local UtilityAI = (require :: any)(Bots:WaitForChild("UtilityAI"))

local OWN_PAD = Vector3.new(0, 0, -84) -- TestArena's pads
local ENEMY_PAD = Vector3.new(0, 0, 84)
local DEATHMATCH = BotConfig.Tactics.Profiles.Deathmatch
local FLAG = BotConfig.Tactics.Profiles.Flag
local EMPTY = { Own = 0, Enemy = 0, Empty = 1, Samples = 10 }
local NONE = { Own = 1, Enemy = 0, Empty = 0, Samples = 10 }
local ENEMY_INK = { Own = 0, Enemy = 1, Empty = 0, Samples = 10 }

local function context(fights: { Vector3 }?, defend: Vector3?): any
	return { OwnPad = OWN_PAD, EnemyPad = ENEMY_PAD, Fights = fights or {}, Defend = defend }
end

local function progressOf(z: number): number
	return UtilityAI.Progress(Vector3.new(0, 0, z), OWN_PAD, ENEMY_PAD)
end

return function(t: TestKit.Context)
	t.describe("modes", function()
		t.it("maps Team Deathmatch and Capture the Flag to tactics; Turf War and the rest keep INKWAVE (no profile)", function()
			t.expect(Tactics.ForMode("TeamDeathmatch")).toBe("Deathmatch")
			t.expect(Tactics.ForMode("CaptureTheFlag")).toBe("Flag")
			t.expect(Tactics.ForMode("TurfWar")).toBe("Turf")
			t.expect(Tactics.ForMode("FreeForAll")).toBe("Turf")
			t.expect(Tactics.ForMode(nil)).toBe("Turf")
			t.expect(Tactics.Profile("Turf")).toBeNil()
			t.expect(Tactics.Profile(nil)).toBeNil()
			t.expect(Tactics.Profile("Deathmatch")).toBe(DEATHMATCH)
			t.expect(Tactics.Profile("Flag")).toBe(FLAG)
		end)
	end)

	t.describe("roam goals", function()
		t.it("Team Deathmatch: never a goal in the enemy spawn zone; the contested middle beats both bases", function()
			local ctx = context()
			-- inside the zone (AvoidRadius around the enemy pad, horizontal): not a goal at all
			t.expect(Tactics.GoalScore(DEATHMATCH, ctx, Vector3.new(0, 0, 84 - DEATHMATCH.AvoidRadius + 1), 40, ENEMY_INK, 0.5, 0)).toBeNil()
			t.expect(Tactics.GoalScore(DEATHMATCH, ctx, Vector3.new(20, 6, 70), 40, ENEMY_INK, 0.5, 0)).toBeNil()
			local middle = Tactics.GoalScore(DEATHMATCH, ctx, Vector3.new(0, 0, 0), 40, NONE, 0.5, 0) :: number
			t.expect(middle).never.toBeNil()
			-- own ink in the middle still beats fresh / enemy ink deep in either half (same distance, same noise)
			local nearHome = Tactics.GoalScore(DEATHMATCH, ctx, Vector3.new(0, 0, -60), 40, EMPTY, 0.5, 0) :: number
			local deepEnemy = Tactics.GoalScore(DEATHMATCH, ctx, Vector3.new(0, 0, 40), 40, ENEMY_INK, 0.5, 0) :: number
			t.expect(middle > nearHome).toBe(true)
			t.expect(middle > deepEnemy).toBe(true)
			-- the cause it replaces: INKWAVE's Turf War score sends the same bot to the enemy ink near the enemy base
			local turfMiddle = UtilityAI.PaintGoalScore(NONE, 40, progressOf(0), 0.5, 0)
			local turfDeep = UtilityAI.PaintGoalScore(ENEMY_INK, 40, progressOf(40), 0.5, 0)
			t.expect(turfDeep > turfMiddle).toBe(true)
			-- the front bonus peaks at FrontProgress and falls off over FrontWidth
			local atFront = Tactics.GoalScore(DEATHMATCH, ctx, Vector3.new(0, 0, 0), 40, NONE, 0, 0) :: number
			local offFront = Tactics.GoalScore(DEATHMATCH, ctx, Vector3.new(0, 0, -25.2), 40, NONE, 0, 0) :: number
			t.expect(atFront - offFront).toBeCloseTo(DEATHMATCH.FrontWeight * (0.15 / DEATHMATCH.FrontWidth), 1e-6)
		end)

		t.it("Team Deathmatch: near home is penalised, a teammate's fight pulls, crowding and distance push away", function()
			-- `away` is as far from the enemy pad as (0, -50) (same progress, same front bonus) but 57 studs from the
			-- own pad; (0, -50) is 34 studs from it, inside HomeRadius
			local away = Vector3.new(40, 0, 84 - math.sqrt(134 * 134 - 40 * 40))
			t.expect(progressOf(-50)).toBeCloseTo(UtilityAI.Progress(away, OWN_PAD, ENEMY_PAD), 1e-6)
			local base = Tactics.GoalScore(DEATHMATCH, context(), away, 40, EMPTY, 0, 0) :: number
			local home = Tactics.GoalScore(DEATHMATCH, context(), Vector3.new(0, 0, -50), 40, EMPTY, 0, 0) :: number
			t.expect(base - home).toBeCloseTo(DEATHMATCH.HomePenalty, 1e-6)
			local fight = Tactics.GoalScore(DEATHMATCH, context({ Vector3.new(40, 0, -20) }), away, 40, EMPTY, 0, 0) :: number
			t.expect(fight - base).toBeCloseTo(DEATHMATCH.RegroupWeight, 1e-6)
			local farFight = Tactics.GoalScore(DEATHMATCH, context({ Vector3.new(-60, 0, 40) }), away, 40, EMPTY, 0, 0) :: number
			t.expect(farFight).toBeCloseTo(base, 1e-6)
			local crowded = Tactics.GoalScore(DEATHMATCH, context(), away, 40, EMPTY, 0, 1) :: number
			t.expect(base - crowded).toBeCloseTo(BotConfig.Paint.TeammateGoalPenalty, 1e-6)
			local far = Tactics.GoalScore(DEATHMATCH, context(), away, 120, EMPTY, 0, 0) :: number
			t.expect(far < base).toBe(true)
		end)

		t.it("Capture the Flag: roam goals push past the middle, never onto the enemy pad", function()
			local defend = Vector3.new(0, 0, -62) -- the own flag's home, 22 studs in front of the own pad
			local ctx = context(nil, defend)
			t.expect(Tactics.GoalScore(FLAG, ctx, Vector3.new(0, 0, 84 - FLAG.AvoidRadius + 1), 40, ENEMY_INK, 0.5, 0)).toBeNil()
			-- (CTF tuning) the line held is FrontProgress (past the middle): it beats the own half with the same ink
			local front = Tactics.GoalScore(FLAG, ctx, Vector3.new(0, 0, 84 - 168 * (1 - FLAG.FrontProgress)), 40, EMPTY, 0.5, 0) :: number
			local nearFlag = Tactics.GoalScore(FLAG, ctx, Vector3.new(0, 0, -40), 40, EMPTY, 0.5, 0) :: number
			t.expect(front - nearFlag).toBeCloseTo(FLAG.FrontWeight, 1e-6)
			local noDefend = Tactics.GoalScore(FLAG, context(), Vector3.new(0, 0, -40), 40, EMPTY, 0.5, 0) :: number
			t.expect(nearFlag - noDefend).toBeCloseTo(FLAG.DefendWeight, 1e-6)
			-- the pad zone (the linger / engagement rule) is the pad itself: the flag base stays outside it
			t.expect(Tactics.InZone(FLAG, ENEMY_PAD, Vector3.new(0, 0, 62))).toBe(false)
			t.expect(Tactics.InZone(FLAG, ENEMY_PAD, Vector3.new(0, 0, 70))).toBe(true)
			t.expect(Tactics.Avoided(FLAG, ENEMY_PAD, Vector3.new(0, 0, 62))).toBe(true)
		end)
	end)

	t.describe("super jump", function()
		local function mate(id: number, z: number, fighting: boolean?): any
			return { Id = id, Feet = Vector3.new(0, 0, z), Alive = true, Available = true, Fighting = fighting }
		end
		local me = Vector3.new(0, 0, -84) -- just respawned on the own pad

		t.it("Team Deathmatch: the teammate nearest the action, never one in the enemy spawn zone", function()
			local mates = { mate(2, 70), mate(3, 10), mate(4, -30), mate(1, -80) }
			-- 2 camps the enemy spawn (INKWAVE's pick: closest to the enemy pad); 3 is in the middle
			t.expect(Tactics.PickSuperJump(DEATHMATCH, 1, me, mates, OWN_PAD, ENEMY_PAD, nil, 72)).toBe(3)
			-- a teammate in a fight near the middle wins over a quiet one at the front
			local fighting = { mate(3, 10), mate(5, -5, true) }
			t.expect(Tactics.PickSuperJump(DEATHMATCH, 1, me, fighting, OWN_PAD, ENEMY_PAD, nil, 72)).toBe(5)
			-- nobody outside the zone and far enough: no jump (walk out)
			t.expect(Tactics.PickSuperJump(DEATHMATCH, 1, me, { mate(2, 70), mate(4, -40) }, OWN_PAD, ENEMY_PAD, nil, 72)).toBeNil()
			-- dead / unavailable teammates never
			local dead = mate(3, 10)
			dead.Alive = false
			local busy = mate(6, 0)
			busy.Available = false
			t.expect(Tactics.PickSuperJump(DEATHMATCH, 1, me, { dead, busy }, OWN_PAD, ENEMY_PAD, nil, 72)).toBeNil()
		end)

		t.it("Capture the Flag: the enemy flag's carrier is escorted; attackers at the enemy flag, never the pad", function()
			-- 7 stands at the front line (FrontProgress), 3 behind it; the carrier is escorted whatever its spot
			local mates = { mate(3, -5), mate(7, 84 - 168 * (1 - FLAG.FrontProgress)) }
			t.expect(Tactics.PickSuperJump(FLAG, 1, me, mates, OWN_PAD, ENEMY_PAD, nil, 72)).toBe(7)
			t.expect(Tactics.PickSuperJump(FLAG, 1, me, mates, OWN_PAD, ENEMY_PAD, 3, 72)).toBe(3)
			-- an attacker fighting at the enemy flag (22 studs in front of the pad) can be reinforced; one on the pad not
			t.expect(Tactics.PickSuperJump(FLAG, 1, me, { mate(8, 62, true) }, OWN_PAD, ENEMY_PAD, nil, 72)).toBe(8)
			t.expect(Tactics.PickSuperJump(FLAG, 1, me, { mate(9, 78, true) }, OWN_PAD, ENEMY_PAD, nil, 72)).toBeNil()
			-- Team Deathmatch keeps the whole 40-stud zone out
			t.expect(Tactics.PickSuperJump(DEATHMATCH, 1, me, { mate(8, 62, true) }, OWN_PAD, ENEMY_PAD, nil, 72)).toBeNil()
		end)
	end)

	t.describe("enemy spawn zone", function()
		t.it("a bot may stay inside for MaxLinger seconds, then leaves and stays out of it for LeaveCooldown", function()
			local zone = Tactics.NewZoneState()
			t.expect(Tactics.StepZone(zone, DEATHMATCH, false, false, 0)).toBe(false)
			t.expect(Tactics.StepZone(zone, DEATHMATCH, true, false, 1)).toBe(false) -- entered at 1
			t.expect(Tactics.StepZone(zone, DEATHMATCH, true, false, 1 + DEATHMATCH.MaxLinger - 0.1)).toBe(false)
			t.expect(Tactics.Leaving(zone, 1 + DEATHMATCH.MaxLinger)).toBe(false)
			local leaveAt = 1 + DEATHMATCH.MaxLinger + 0.1
			t.expect(Tactics.StepZone(zone, DEATHMATCH, true, false, leaveAt)).toBe(true)
			t.expect(Tactics.Leaving(zone, leaveAt + DEATHMATCH.LeaveCooldown - 0.1)).toBe(true)
			t.expect(Tactics.Leaving(zone, leaveAt + DEATHMATCH.LeaveCooldown + 0.1)).toBe(false)
			-- still inside MaxLinger later: sent out again; stepping out resets the timer
			t.expect(Tactics.StepZone(zone, DEATHMATCH, true, false, leaveAt + DEATHMATCH.MaxLinger + 0.2)).toBe(true)
			t.expect(Tactics.StepZone(zone, DEATHMATCH, false, false, leaveAt + 5)).toBe(false)
			t.expect(zone.Since).toBe(-1)
			-- a Capture the Flag objective plan is exempt
			local carrier = Tactics.NewZoneState()
			for second = 0, 20 do
				t.expect(Tactics.StepZone(carrier, FLAG, true, true, second)).toBe(false)
			end
			Tactics.ResetZone(zone)
			t.expect(Tactics.Leaving(zone, leaveAt)).toBe(false)
		end)

		t.it("engages an enemy inside its spawn zone only in self-defence or return fire; spawn-protected never", function()
			local feet = Vector3.new(0, 0, 30)
			local outside = { Id = 2, Feet = Vector3.new(0, 0, 20), Alive = true }
			local onDeck = { Id = 3, Feet = Vector3.new(0, 0, 80), Alive = true }
			local close = { Id = 4, Feet = Vector3.new(0, 0, 46), Alive = true } -- in the zone, 16 studs away
			local protected = { Id = 5, Feet = Vector3.new(0, 0, 20), Alive = true, Protected = true }
			t.expect(Tactics.Engageable(DEATHMATCH, ENEMY_PAD, feet, outside, math.huge, false)).toBe(true)
			t.expect(Tactics.Engageable(DEATHMATCH, ENEMY_PAD, feet, onDeck, math.huge, false)).toBe(false)
			t.expect(Tactics.Engageable(DEATHMATCH, ENEMY_PAD, feet, onDeck, 0.5, false)).toBe(true) -- it just hit us
			t.expect(Tactics.Engageable(DEATHMATCH, ENEMY_PAD, feet, close, math.huge, false)).toBe(true)
			t.expect(Tactics.Engageable(DEATHMATCH, ENEMY_PAD, feet, close, math.huge, true)).toBe(false) -- leaving
			t.expect(Tactics.Engageable(DEATHMATCH, ENEMY_PAD, feet, protected, 0, false)).toBe(false)
			local out = Tactics.Filter({ onDeck }, DEATHMATCH, ENEMY_PAD, feet, { outside, onDeck, close, protected }, math.huge, false)
			t.expect(#out).toBe(2)
			t.expect(out[1].Id).toBe(2)
			t.expect(out[2].Id).toBe(4)
			-- without an enemy pad (no team map) only spawn protection matters
			t.expect(Tactics.Engageable(DEATHMATCH, nil, feet, onDeck, math.huge, false)).toBe(true)
		end)

		t.it("hunts a fresh sighting outside the avoided zone until it is reached", function()
			local feet = Vector3.new(0, 0, -40)
			t.expect(Tactics.HuntValid(DEATHMATCH, ENEMY_PAD, feet, Vector3.new(0, 0, 10), 6, 1)).toBe(true)
			t.expect(Tactics.HuntValid(DEATHMATCH, ENEMY_PAD, feet, Vector3.new(0, 0, 10), 6, 7)).toBe(false) -- too old
			t.expect(Tactics.HuntValid(DEATHMATCH, ENEMY_PAD, feet, Vector3.new(0, 0, 60), 6, 1)).toBe(false) -- in the zone
			t.expect(Tactics.HuntValid(DEATHMATCH, ENEMY_PAD, feet, Vector3.new(0, 0, -35), 6, 1)).toBe(false) -- reached
			t.expect(Tactics.HuntValid(DEATHMATCH, ENEMY_PAD, feet, nil, 6, 1)).toBe(false)
		end)
	end)
end
