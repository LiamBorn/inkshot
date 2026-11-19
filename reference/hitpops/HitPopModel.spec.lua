--!strict
-- HitPopModel: the crit rule, the "+Np" damage pop's timeline and rows, and the Crit! / Kill! flights
-- (the reference clip's beats, as pure functions of time).

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local ViewModels = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.ViewModels
local HitPopModel = require(ViewModels.HitPopModel)
local HitMarkerModel = require(ViewModels.HitMarkerModel)

local DAMAGE = HitPopModel.Damage
local WORD = HitPopModel.Word

local function peak(sample: (number) -> number, from: number, to: number): number
	local best = -math.huge
	for step = 0, 60 do
		best = math.max(best, sample(from + (to - from) * step / 60))
	end
	return best
end

return function(t: TestKit.Context)
	t.describe("crits and damage text", function()
		t.it("a crit is a single hit of 60 or more (the crosshair's heavy hit), never a blocked one", function()
			t.expect(HitPopModel.CritDamage).toBe(HitMarkerModel.HeavyDamage)
			t.expect(HitPopModel.isCrit(59.9, false)).toBe(false)
			t.expect(HitPopModel.isCrit(60, false)).toBe(true)
			t.expect(HitPopModel.isCrit(160, false)).toBe(true)
			t.expect(HitPopModel.isCrit(125, true)).toBe(false)
			t.expect(HitPopModel.isCrit(0 / 0, false)).toBe(false)
		end)

		t.it("reads like the turf pops: +36p, whole points, at least +1p", function()
			t.expect(HitPopModel.damageText(36)).toBe("+36p")
			t.expect(HitPopModel.damageText(59.6)).toBe("+60p")
			t.expect(HitPopModel.damageText(0.2)).toBe("+1p")
			t.expect(HitPopModel.damageText(0 / 0)).toBe("+1p")
		end)
	end)

	t.describe("damage pops", function()
		t.it("pop with an overshoot, rise and fade out by 0.7 s", function()
			t.expect(HitPopModel.damagePose(0, -1).Scale).toBeCloseTo(DAMAGE.PopFrom, 1e-6)
			local top = peak(function(age)
				return HitPopModel.damagePose(age, -1).Scale
			end, 0, DAMAGE.PopTime)
			t.expect(top).toBeGreaterThan(1.05)
			local settled = HitPopModel.damagePose(0.3, -1)
			t.expect(settled.Scale).toBe(1)
			t.expect(settled.Alpha).toBe(1)
			t.expect(settled.Offset.Y).toBeLessThan(HitPopModel.damagePose(0.1, -1).Offset.Y)
			local fading = HitPopModel.damagePose(0.63, -1)
			t.expect(fading.Alpha).toBeGreaterThan(0)
			t.expect(fading.Alpha).toBeLessThan(1)
			t.expect(HitPopModel.damagePose(0.69, -1).Done).toBe(false)
			t.expect(HitPopModel.damagePose(DAMAGE.Life, -1).Done).toBe(true)
		end)

		t.it("a hit added into a pop bumps it for 0.12 s", function()
			t.expect(HitPopModel.damagePose(0.3, 0).Scale).toBeCloseTo(1 + DAMAGE.BumpScale, 1e-6)
			t.expect(HitPopModel.damagePose(0.3, 0.2).Scale).toBe(1)
			t.expect(HitPopModel.merges(0, 0.06)).toBe(true)
			t.expect(HitPopModel.merges(0, 0.07)).toBe(false)
		end)

		t.it("line up to the right of the victim and start over after 4 or a pause", function()
			local rows = HitPopModel.newRows()
			local slot, x = rows:Place(7, 0, 40)
			t.expect(slot).toBe(0)
			t.expect(x).toBe(0)
			slot, x = rows:Place(7, 0.1, 40)
			t.expect(slot).toBe(1)
			t.expect(x).toBe(20 + DAMAGE.RowGap + 20)
			slot, x = rows:Place(7, 0.2, 60)
			t.expect(slot).toBe(2)
			t.expect(x).toBe(46 + 20 + DAMAGE.RowGap + 30)
			rows:Place(7, 0.3, 40)
			slot, x = rows:Place(7, 0.4, 40)
			t.expect(slot).toBe(0) -- the fifth pop starts a new row on the victim
			t.expect(x).toBe(0)
			t.expect((rows:Place(8, 0.4, 40))).toBe(0) -- every victim has its own row
			t.expect((rows:Place(7, 0.5, 40))).toBe(1)
			t.expect((rows:Place(7, 0.5 + DAMAGE.RowIdle + 0.01, 40))).toBe(0)
			local offset = HitPopModel.slotOffset(1, 46)
			t.expect(offset.X).toBe(46)
			t.expect(offset.Y).toBe(-DAMAGE.SlotJitter)
		end)
	end)

	t.describe("Crit! and Kill!", function()
		t.it("Crit! springs out of the hit growing from 0.35, tilts, flies on up and fades by 0.9 s", function()
			local start = HitPopModel.wordPose("Crit", 0, 1)
			t.expect(start.Offset.Magnitude).toBe(0)
			t.expect(start.Scale).toBeCloseTo(0.35, 1e-6)
			local landed = HitPopModel.wordPose("Crit", WORD.Crit.LaunchTime, 1)
			t.expect(landed.Offset.X).toBeCloseTo(WORD.Crit.Rest.X, 1e-6)
			t.expect(landed.Offset.Y).toBeCloseTo(WORD.Crit.Rest.Y, 1e-6)
			t.expect(landed.Rotation).toBeCloseTo(WORD.Crit.Tilt, 1e-6)
			local later = HitPopModel.wordPose("Crit", 0.5, 1)
			t.expect(later.Offset.Y).toBeLessThan(landed.Offset.Y)
			t.expect(later.Alpha).toBe(1)
			t.expect(HitPopModel.wordPose("Crit", 0.8, 1).Alpha).toBeLessThan(1)
			t.expect(HitPopModel.wordPose("Crit", 0.9, 1).Done).toBe(true)
		end)

		t.it("the left side mirrors the flight and the tilt", function()
			local right = HitPopModel.wordPose("Crit", 0.4, 1)
			local left = HitPopModel.wordPose("Crit", 0.4, -1)
			t.expect(left.Offset.X).toBeCloseTo(-right.Offset.X, 1e-9)
			t.expect(left.Offset.Y).toBeCloseTo(right.Offset.Y, 1e-9)
			t.expect(left.Rotation).toBeCloseTo(-right.Rotation, 1e-9)
		end)

		t.it("Kill! pops harder, rises nearly straight up and stays longer", function()
			local function top(kind: HitPopModel.WordKind): number
				return peak(function(age)
					return HitPopModel.wordPose(kind, age, 1).Scale
				end, 0, 0.2)
			end
			t.expect(top("Kill")).toBeGreaterThan(top("Crit"))
			local landed = HitPopModel.wordPose("Kill", WORD.Kill.LaunchTime, 1)
			t.expect(math.abs(landed.Offset.X)).toBeLessThan(math.abs(landed.Offset.Y) / 4)
			t.expect(HitPopModel.wordPose("Kill", 1.0, 1).Done).toBe(false)
			t.expect(HitPopModel.wordPose("Kill", 1.1, 1).Done).toBe(true)
		end)

		t.it("crits in quick succession alternate sides", function()
			t.expect(HitPopModel.critSide(-math.huge, -1, 0)).toBe(1)
			t.expect(HitPopModel.critSide(0, 1, 0.3)).toBe(-1)
			t.expect(HitPopModel.critSide(0, -1, 0.3)).toBe(1)
			t.expect(HitPopModel.critSide(0, 1, 0.7)).toBe(1)
		end)
	end)
end
