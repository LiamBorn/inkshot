--!strict
-- CombatTextModel: the crit rule, damage-number timeline and rows, the Crit!/Kill! flights and the
-- "<victim> +100p" popup (the reference clip's beats, as pure functions of time).

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local ViewModels = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.ViewModels
local CombatTextModel = require(ViewModels.CombatTextModel)
local HitMarkerModel = require(ViewModels.HitMarkerModel)

local NUMBER = CombatTextModel.Number
local REST = Vector2.new(98, -85)

local function peak(sample: (number) -> number, from: number, to: number): number
	local best = -math.huge
	for step = 0, 60 do
		best = math.max(best, sample(from + (to - from) * step / 60))
	end
	return best
end

return function(t: TestKit.Context)
	t.describe("crits and amounts", function()
		t.it("a crit is a single hit of 60 or more (the crosshair's heavy hit), never a blocked one", function()
			t.expect(CombatTextModel.CritDamage).toBe(HitMarkerModel.HeavyDamage)
			t.expect(CombatTextModel.isCrit(59.9, false)).toBe(false)
			t.expect(CombatTextModel.isCrit(60, false)).toBe(true)
			t.expect(CombatTextModel.isCrit(160, false)).toBe(true)
			t.expect(CombatTextModel.isCrit(125, true)).toBe(false)
			t.expect(CombatTextModel.isCrit(0 / 0, false)).toBe(false)
		end)

		t.it("shows whole damage, at least 1", function()
			t.expect(CombatTextModel.amountText(36)).toBe("36")
			t.expect(CombatTextModel.amountText(35.6)).toBe("36")
			t.expect(CombatTextModel.amountText(0.2)).toBe("1")
			t.expect(CombatTextModel.amountText(0 / 0)).toBe("1")
		end)
	end)

	t.describe("damage numbers", function()
		t.it("pop with an overshoot, rise and fade out by 0.7 s", function()
			t.expect(CombatTextModel.numberPose(0, -1).Scale).toBeCloseTo(NUMBER.PopFrom, 1e-6)
			local top = peak(function(age)
				return CombatTextModel.numberPose(age, -1).Scale
			end, 0, NUMBER.PopTime)
			t.expect(top).toBeGreaterThan(1.05)
			local settled = CombatTextModel.numberPose(0.3, -1)
			t.expect(settled.Scale).toBe(1)
			t.expect(settled.Alpha).toBe(1)
			t.expect(settled.Offset.Y).toBeLessThan(CombatTextModel.numberPose(0.1, -1).Offset.Y)
			local fading = CombatTextModel.numberPose(0.63, -1)
			t.expect(fading.Alpha).toBeGreaterThan(0)
			t.expect(fading.Alpha).toBeLessThan(1)
			t.expect(CombatTextModel.numberPose(0.69, -1).Done).toBe(false)
			t.expect(CombatTextModel.numberPose(NUMBER.Life, -1).Done).toBe(true)
		end)

		t.it("a hit added into a number bumps it for 0.12 s", function()
			t.expect(CombatTextModel.numberPose(0.3, 0).Scale).toBeCloseTo(1 + NUMBER.BumpScale, 1e-6)
			t.expect(CombatTextModel.numberPose(0.3, 0.2).Scale).toBe(1)
			t.expect(CombatTextModel.merges(0, 0.06)).toBe(true)
			t.expect(CombatTextModel.merges(0, 0.07)).toBe(false)
		end)

		t.it("line up to the right of the victim and start over after 4 or a pause", function()
			local rows = CombatTextModel.newRows()
			local slot, x = rows:Place(7, 0, 40)
			t.expect(slot).toBe(0)
			t.expect(x).toBe(0)
			slot, x = rows:Place(7, 0.1, 40)
			t.expect(slot).toBe(1)
			t.expect(x).toBe(20 + NUMBER.RowGap + 20)
			slot, x = rows:Place(7, 0.2, 60)
			t.expect(slot).toBe(2)
			t.expect(x).toBe(52 + 20 + NUMBER.RowGap + 30)
			rows:Place(7, 0.3, 40)
			slot, x = rows:Place(7, 0.4, 40)
			t.expect(slot).toBe(0) -- the fifth number starts a new row on the victim
			t.expect(x).toBe(0)
			t.expect((rows:Place(8, 0.4, 40))).toBe(0) -- every victim has its own row
			t.expect((rows:Place(7, 0.5, 40))).toBe(1)
			t.expect((rows:Place(7, 0.5 + NUMBER.RowIdle + 0.01, 40))).toBe(0)
			local offset = CombatTextModel.slotOffset(1, 52)
			t.expect(offset.X).toBe(52)
			t.expect(offset.Y).toBe(-NUMBER.SlotJitter)
			t.expect(CombatTextModel.textWidth("125", 100)).toBeCloseTo(3 * NUMBER.CharWidth * 100, 1e-9)
		end)
	end)

	t.describe("Crit! and Kill!", function()
		t.it("Crit! springs to the template's offset growing from 0.35, then drifts up and fades by 0.9 s", function()
			local start = CombatTextModel.wordPose("Crit", 0, REST, 1, -5)
			t.expect(start.Offset.Magnitude).toBe(0)
			t.expect(start.Scale).toBeCloseTo(0.35, 1e-6)
			local landed = CombatTextModel.wordPose("Crit", CombatTextModel.Word.Crit.LaunchTime, REST, 1, -5)
			t.expect(landed.Offset.X).toBeCloseTo(REST.X, 1e-6)
			t.expect(landed.Offset.Y).toBeCloseTo(REST.Y, 1e-6)
			t.expect(landed.Rotation).toBe(-5)
			local later = CombatTextModel.wordPose("Crit", 0.5, REST, 1, -5)
			t.expect(later.Offset.Y).toBeLessThan(landed.Offset.Y)
			t.expect(later.Alpha).toBe(1)
			t.expect(CombatTextModel.wordPose("Crit", 0.8, REST, 1, -5).Alpha).toBeLessThan(1)
			t.expect(CombatTextModel.wordPose("Crit", 0.9, REST, 1, -5).Done).toBe(true)
		end)

		t.it("the left side mirrors the flight and the tilt", function()
			local right = CombatTextModel.wordPose("Crit", 0.4, REST, 1, -5)
			local left = CombatTextModel.wordPose("Crit", 0.4, REST, -1, -5)
			t.expect(left.Offset.X).toBeCloseTo(-right.Offset.X, 1e-9)
			t.expect(left.Offset.Y).toBeCloseTo(right.Offset.Y, 1e-9)
			t.expect(left.Rotation).toBe(5)
		end)

		t.it("Kill! pops harder and stays longer", function()
			local function top(kind: CombatTextModel.WordKind): number
				return peak(function(age)
					return CombatTextModel.wordPose(kind, age, REST, 1, 0).Scale
				end, 0, 0.2)
			end
			t.expect(top("Kill")).toBeGreaterThan(top("Crit"))
			t.expect(CombatTextModel.wordPose("Kill", 1.0, REST, 1, 0).Done).toBe(false)
			t.expect(CombatTextModel.wordPose("Kill", 1.1, REST, 1, 0).Done).toBe(true)
		end)

		t.it("crits in quick succession alternate sides", function()
			t.expect(CombatTextModel.critSide(-math.huge, -1, 0)).toBe(1)
			t.expect(CombatTextModel.critSide(0, 1, 0.3)).toBe(-1)
			t.expect(CombatTextModel.critSide(0, -1, 0.3)).toBe(1)
			t.expect(CombatTextModel.critSide(0, 1, 0.7)).toBe(1)
		end)
	end)

	t.describe("splat popup", function()
		t.it("slams the name in at 2.2x, settles with a small undershoot and pops the points after", function()
			local first = CombatTextModel.popupPose(0)
			t.expect(first.NameScale).toBe(2.2)
			t.expect(first.PointsScale).toBe(0)
			t.expect(CombatTextModel.popupPose(0.09).NameScale).toBe(2.2)
			local low = -peak(function(age)
				return -CombatTextModel.popupPose(age).NameScale
			end, 0.1, 0.3)
			t.expect(low).toBeLessThan(1)
			t.expect(CombatTextModel.popupPose(0.3).NameScale).toBeCloseTo(1, 1e-6)
			t.expect(CombatTextModel.popupPose(0.17).PointsScale).toBe(0)
			t.expect(CombatTextModel.popupPose(0.4).PointsScale).toBeCloseTo(1, 1e-6)
		end)

		t.it("holds 3.2 s and fades out over 0.35 s", function()
			t.expect(CombatTextModel.popupPose(3.1).Alpha).toBe(1)
			t.expect(CombatTextModel.popupPose(3.4).Alpha).toBeLessThan(1)
			t.expect(CombatTextModel.popupPose(3.5).Done).toBe(false)
			t.expect(CombatTextModel.popupPose(3.56).Done).toBe(true)
			t.expect(CombatTextModel.popupDuration()).toBeCloseTo(3.55, 1e-9)
		end)
	end)
end
