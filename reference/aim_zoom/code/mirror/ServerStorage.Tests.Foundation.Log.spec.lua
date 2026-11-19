--!strict
-- Tests for Shared/Utilities/Log (Chat 01).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

type Line = { Level: string, Tag: string, Message: string }

return function(t: TestKit.Context)
	local lines: { Line } = {}

	local function levels(): { string }
		local result = {}
		for _, line in lines do
			table.insert(result, line.Level)
		end
		return result
	end

	t.beforeEach(function()
		Log.Reset()
		table.clear(lines)
		Log.SetSink(function(level: Log.Level, tag: string, message: string)
			table.insert(lines, { Level = level :: string, Tag = tag, Message = message })
		end)
	end)

	t.afterEach(function()
		Log.Reset()
	end)

	t.describe("levels", function()
		t.it("emits Info, Warn and Error by default and hides Debug", function()
			local log = Log.new("Spec")
			log:Debug("debug")
			log:Info("info")
			log:Warn("warn")
			log:Error("error")
			t.expect(levels()).toEqual({ "Info", "Warn", "Error" })
			t.expect(lines[1].Tag).toBe("Spec")
			t.expect(Log.GetLevel()).toBe("Info")
		end)

		t.it("filters every tag with SetLevel", function()
			local log = Log.new("Spec")
			Log.SetLevel("Warn")
			log:Info("hidden")
			log:Warn("shown")
			Log.SetLevel("Debug")
			log:Debug("now shown")
			Log.SetLevel("Off")
			log:Error("silenced")
			t.expect(levels()).toEqual({ "Warn", "Debug" })
		end)

		t.it("overrides one tag with SetTagLevel and clears it with nil", function()
			local noisy = Log.new("Noisy")
			local other = Log.new("Other")
			Log.SetTagLevel("Noisy", "Error")
			noisy:Warn("hidden")
			other:Warn("shown")
			noisy:Error("shown")
			t.expect(Log.GetLevel("Noisy")).toBe("Error")
			t.expect(Log.GetLevel("Other")).toBe("Info")
			Log.SetTagLevel("Noisy", nil)
			noisy:Warn("shown again")
			t.expect(#lines).toBe(3)
			t.expect(lines[3].Message).toBe("shown again")
			Log.SetTagLevel("Other", "Debug")
			other:Debug("tag debug")
			t.expect(lines[4].Level).toBe("Debug")
		end)

		t.it("reports IsEnabled per level", function()
			local log = Log.new("Spec")
			t.expect(log:IsEnabled("Debug")).toBe(false)
			t.expect(log:IsEnabled("Info")).toBe(true)
			t.expect(log:IsEnabled("Off")).toBe(false)
			Log.SetLevel("Off")
			t.expect(log:IsEnabled("Error")).toBe(false)
		end)

		t.it("Reset restores the defaults", function()
			Log.SetLevel("Error")
			Log.SetTagLevel("X", "Debug")
			Log.Reset()
			t.expect(Log.GetLevel()).toBe("Info")
			t.expect(Log.GetLevel("X")).toBe("Info")
		end)

		t.it("rejects invalid levels and tags", function()
			t.expect(function()
				Log.SetLevel("Loud" :: any)
			end).toThrow("level must be")
			t.expect(function()
				Log.SetTagLevel("Spec", 3 :: any)
			end).toThrow("level must be")
			t.expect(function()
				Log.SetTagLevel("", "Info")
			end).toThrow("tag must be a non-empty string")
			t.expect(function()
				Log.new("")
			end).toThrow("tag must be a non-empty string")
			t.expect(function()
				Log.new(nil :: any)
			end).toThrow("tag must be a non-empty string")
			t.expect(function()
				Log.new("Spec"):IsEnabled("Verbose" :: any)
			end).toThrow("level must be")
			t.expect(function()
				Log.SetSink(5 :: any)
			end).toThrow("sink must be a function")
		end)

		t.it("raises invalid-level errors at the caller", function()
			for _, call in {
				function()
					Log.SetLevel("Loud" :: any)
				end,
				function()
					Log.SetTagLevel("Spec", "Loud" :: any)
				end,
				function()
					Log.new("Spec"):IsEnabled("Loud" :: any)
				end,
			} do
				local ok, err = pcall(call :: () -> ...any)
				t.expect(ok).toBe(false)
				t.expect(tostring(err)).toContain("Log.spec")
			end
		end)
	end)

	t.describe("formatting", function()
		t.it("uses string.format semantics", function()
			local log = Log.new("Spec")
			log:Info("%s has %d items at %.1f%%", "bag", 3, 99.44)
			t.expect(lines[1].Message).toBe("bag has 3 items at 99.4%")
		end)

		t.it("uses the text verbatim when there are no arguments", function()
			local log = Log.new("Spec")
			log:Info("100% literal %d")
			t.expect(lines[1].Message).toBe("100% literal %d")
		end)

		t.it("never throws on a bad format or bad arguments", function()
			local log = Log.new("Spec")
			log:Warn("%d apples", "many")
			log:Info("%s %s", "only one")
			t.expect(#lines).toBe(2)
			t.expect(lines[1].Message).toContain("format error")
			t.expect(lines[1].Message).toContain("many")
			t.expect(lines[2].Message).toContain("format error")
		end)

		t.it("formats nothing when the level filters the message", function()
			local log = Log.new("Spec")
			local formatted = false
			local probe = setmetatable({}, {
				__tostring = function()
					formatted = true
					return "probe"
				end,
			})
			log:Debug("%s", probe)
			t.expect(formatted).toBe(false)
			t.expect(#lines).toBe(0)
		end)

		t.it("Error reports without throwing", function()
			local log = Log.new("Spec")
			t.expect(function()
				log:Error("failed: %s", "reason")
			end).never.toThrow()
			t.expect(lines[1].Level).toBe("Error")
			t.expect(lines[1].Message).toBe("failed: reason")
		end)

		t.it("stays silent at level Off even without a sink", function()
			Log.SetSink(nil)
			Log.SetLevel("Off")
			local log = Log.new("Spec")
			t.expect(function()
				log:Info("silenced")
				log:Error("silenced")
			end).never.toThrow()
		end)
	end)
end
