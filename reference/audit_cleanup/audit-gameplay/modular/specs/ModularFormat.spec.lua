--!strict
--[[
	Audit/Gameplay/ModularFormat (audit 2026-11-12, Modular; reference/audit_cleanup/audit-gameplay/CHANGES.md)
	Shared/Utilities/Format replaces identical copies of two formatters: commas (Quests/QuestDraw, Missions/MissionsTrack,
	the match HUD's HudCallouts) and clock (MatchmakingController Banner / MatchingBar / MatchmakingModel, Menus
	QueueModel). Pins: each gives the copies' exact text over a sweep of values (the copies' bodies are kept below,
	verbatim, as the reference), plus a few literals.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Format = require(ReplicatedStorage.Shared.Utilities.Format) :: any

-- the copies' bodies, verbatim (today's text)
local function oldCommas(n: number): string
	local text = tostring(math.floor(n))
	local sign, digits = string.match(text, "^(%-?)(%d+)$")
	if digits == nil then
		return text
	end
	local out = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")))
	if string.sub(out, 1, 1) == "," then
		out = string.sub(out, 2)
	end
	return (sign or "") .. out
end

local function oldClock(seconds: number): string
	local total = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", total // 60, total % 60)
end

local NUMBERS = { 0, 1, -1, 7, 12, 123, 999, -999, 1000, -1000, 1234, -1234, 9999.99, 10000, 123456, -123456, 1234567.8,
	-0.5, 0.5, 1e9, -1e9, 2 ^ 31, 2 ^ 53, 0 / 0, math.huge, -math.huge }
local SECONDS = { 0, 0.4, 1, 9.99, 59, 59.99, 60, 61, 75.9, 599, 3599, 3600, 7322, 86399, -3, -0.1 }

return function(t: TestKit.Context)
	t.describe("Audit: Shared/Utilities/Format keeps the copies' text (Modular)", function()
		t.it("commas matches the copies over a sweep, and the literals", function()
			for _, value in NUMBERS do
				t.expect(Format.commas(value)).toBe(oldCommas(value))
			end
			t.expect(Format.commas(1234567.8)).toBe("1,234,567")
			t.expect(Format.commas(-1234)).toBe("-1,234")
			t.expect(Format.commas(999)).toBe("999")
			t.expect(Format.commas(1e9)).toBe("1,000,000,000")
			t.expect(Format.commas(-0.5)).toBe("-1")
		end)

		t.it("clock matches the copies over a sweep, and the literals", function()
			for _, value in SECONDS do
				t.expect(Format.clock(value)).toBe(oldClock(value))
			end
			t.expect(Format.clock(75.9)).toBe("1:15")
			t.expect(Format.clock(3600)).toBe("60:00")
			t.expect(Format.clock(-3)).toBe("0:00")
			t.expect(Format.clock(9.99)).toBe("0:09")
		end)
	end)
end
