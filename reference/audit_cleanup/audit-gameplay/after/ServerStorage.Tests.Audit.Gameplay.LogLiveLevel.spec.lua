--!strict
--[[
	Audit/Gameplay/LogLiveLevel (audit 2026-11-13, Round 4, shared#34; reference/audit_cleanup/audit-gameplay/CHANGES.md
	"Round 4"): Log's live switch. Outside Studio a VM starts at the Log module's LiveLevel attribute when it names a level,
	else at "Info" (unset = today's behaviour); Studio always starts at "Info".
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(ReplicatedStorage.Shared.Utilities.Log) :: any
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

return function(t: TestKit.Context)
	t.describe("Log.liveLevel (shared#34)", function()
		t.it("keeps Studio at Info whatever the switch says", function()
			t.expect(Log.liveLevel(nil, true)).toBe("Info")
			t.expect(Log.liveLevel("Warn", true)).toBe("Info")
			t.expect(Log.liveLevel("Off", true)).toBe("Info")
		end)

		t.it("starts a live VM at the switch's level, or at Info when it is unset or not a level", function()
			t.expect(Log.liveLevel(nil, false)).toBe("Info") -- unset: today's live level
			t.expect(Log.liveLevel("Warn", false)).toBe("Warn")
			t.expect(Log.liveLevel("Error", false)).toBe("Error")
			t.expect(Log.liveLevel("Off", false)).toBe("Off")
			t.expect(Log.liveLevel("Debug", false)).toBe("Debug")
			t.expect(Log.liveLevel("Loud", false)).toBe("Info")
			t.expect(Log.liveLevel(3, false)).toBe("Info")
		end)

		t.it("Reset still puts a Studio VM back at Info", function()
			Log.SetLevel("Error")
			Log.Reset()
			t.expect(Log.GetLevel()).toBe("Info")
		end)
	end)
end
