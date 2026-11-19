--!strict
-- HUD timer presentation: m:ss formatting (ceil), styles, one-minute and final-ten events.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local TimerModel = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.ViewModels.TimerModel)

local function kinds(events: { TimerModel.TimerEvent }): { string }
	local list = {}
	for _, event in events do
		table.insert(list, if event.Value ~= nil then event.Kind .. event.Value else event.Kind)
	end
	return list
end

return function(t: TestKit.Context)
	t.describe("format", function()
		t.it("shows m:ss rounded up", function()
			t.expect(TimerModel.format(180)).toBe("3:00")
			t.expect(TimerModel.format(125)).toBe("2:05")
			t.expect(TimerModel.format(124.2)).toBe("2:05")
			t.expect(TimerModel.format(60.01)).toBe("1:01")
			t.expect(TimerModel.format(9.5)).toBe("0:10")
			t.expect(TimerModel.format(0.2)).toBe("0:01")
			t.expect(TimerModel.format(600)).toBe("10:00")
		end)

		t.it("never shows negative or NaN time", function()
			t.expect(TimerModel.format(0)).toBe("0:00")
			t.expect(TimerModel.format(-4)).toBe("0:00")
			t.expect(TimerModel.format(0 / 0)).toBe("0:00")
		end)
	end)

	t.describe("style", function()
		t.it("switches to last minute at 60 s and final ten at 10 s", function()
			t.expect(TimerModel.style(61, 180)).toBe("Normal")
			t.expect(TimerModel.style(60, 180)).toBe("LastMinute")
			t.expect(TimerModel.style(10.5, 180)).toBe("LastMinute")
			t.expect(TimerModel.style(10, 180)).toBe("FinalTen")
			t.expect(TimerModel.style(0, 180)).toBe("FinalTen")
		end)

		t.it("skips the last-minute style for matches of a minute or less", function()
			t.expect(TimerModel.style(45, 60)).toBe("Normal")
			t.expect(TimerModel.style(45, 90)).toBe("LastMinute")
			t.expect(TimerModel.style(45, nil)).toBe("LastMinute")
		end)

		t.it("gives the countdown number only inside the final ten", function()
			t.expect(TimerModel.countdownValue(10.9)).toBeNil()
			t.expect(TimerModel.countdownValue(10)).toBe(10)
			t.expect(TimerModel.countdownValue(3.2)).toBe(4)
			t.expect(TimerModel.countdownValue(0.4)).toBe(1)
			t.expect(TimerModel.countdownValue(0)).toBeNil()
		end)
	end)

	t.describe("tracker", function()
		t.it("fires one-minute once and one count per whole second", function()
			local tracker = TimerModel.new()
			local all: { string } = {}
			local remaining = 62.5
			while remaining > -0.5 do
				for _, kind in kinds(tracker:Update(remaining)) do
					table.insert(all, kind)
				end
				remaining -= 0.1
			end
			t.expect(all).toEqual({
				"OneMinute",
				"Count10",
				"Count9",
				"Count8",
				"Count7",
				"Count6",
				"Count5",
				"Count4",
				"Count3",
				"Count2",
				"Count1",
				"Expired",
			})
		end)

		t.it("does not announce the last minute when joining below 60 s", function()
			local tracker = TimerModel.new()
			t.expect(kinds(tracker:Update(45))).toEqual({})
			t.expect(kinds(tracker:Update(44))).toEqual({})
		end)

		t.it("shows the current number when it starts inside the final ten", function()
			local tracker = TimerModel.new()
			t.expect(kinds(tracker:Update(7.4))).toEqual({ "Count8" })
			t.expect(kinds(tracker:Update(7.2))).toEqual({})
			t.expect(kinds(tracker:Update(6.9))).toEqual({ "Count7" })
		end)

		t.it("re-arms when the clock jumps up for a new match", function()
			local tracker = TimerModel.new()
			tracker:Update(61)
			t.expect(kinds(tracker:Update(59.9))).toEqual({ "OneMinute" })
			t.expect(kinds(tracker:Update(180))).toEqual({})
			tracker:Update(60.5)
			t.expect(kinds(tracker:Update(59.5))).toEqual({ "OneMinute" })
		end)
	end)
end
