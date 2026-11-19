-- (2026-11-06, reference/wipe_speed) Patches ServerStorage.Tests.UIKit["OpenWipe.spec"] in place (its dotted name stops
-- multi_edit / script_read). Before: len 10920, sum 1846610508. Each replacement must match exactly once.
local spec = game.ServerStorage.Tests.UIKit:FindFirstChild("OpenWipe.spec")
local src = spec.Source

local function replace(old: string, new: string)
	local a, b = string.find(src, old, 1, true)
	assert(a ~= nil, "missing: " .. old:sub(1, 60))
	assert(string.find(src, old, b + 1, true) == nil, "twice: " .. old:sub(1, 60))
	src = src:sub(1, a - 1) .. new .. src:sub(b + 1)
end

replace(
	"local QUIET: OpenWipe.Options = { Manual = true, Hold = 0, Color = BLUE, Sound = false }\n",
	[==[local QUIET: OpenWipe.Options = { Manual = true, Hold = 0, Color = BLUE, Sound = false }

-- (2026-11-06, reference/wipe_speed) A hair past the open wipe's cover at its Speed (StepAt is real seconds; the wipe's
-- clock is real seconds x Speed, so the exact cover time can land a rounding error short).
local function coverAt(): number
	return OpenWipe.coverTime() + 1e-6
end
]==]
)

replace(
	[==[		t.it("ships switched on, in the full SPAWN style, with SPAWN's covered beat and its ink", function()
			t.expect(OpenWipe.IsEnabled()).toBe(true)
			t.expect(OpenWipe.style()).toBe("Full")
			t.expect(OpenWipe.Inspect().Hold).toBeCloseTo(0.35, 1e-9)]==],
	[==[		t.it("ships switched on, in the full SPAWN style at 3x its pace with a short beat, in SPAWN's ink", function()
			t.expect(OpenWipe.IsEnabled()).toBe(true)
			t.expect(OpenWipe.style()).toBe("Full")
			-- (2026-11-06, user: "Opening should be a lot quicker"; reference/wipe_speed) 3x SPAWN's old pace, a 0.1 s beat
			t.expect(OpenWipe.Inspect().Hold).toBeCloseTo(0.1, 1e-9)
			t.expect(OpenWipe.speed()).toBeCloseTo(3, 1e-9)
			t.expect(OpenWipe.Inspect().Speed).toBeCloseTo(3, 1e-9)
			t.expect(OpenWipe.coverTime()).toBeCloseTo(SplatWipe.coverTime() / 3, 1e-9)]==]
)

replace(
	[==[				handle:StepAt(SplatWipe.coverTime() * 0.5)
				t.expect(covered).toBe(0)
				-- covered: the screen goes up; no beat here (Hold 0): the hole starts opening on it
				handle:StepAt(SplatWipe.coverTime())
				t.expect(covered).toBe(1)
				t.expect(revealed).toBe(1)
				t.expect(handle:GetPhase()).toBe("Clearing")
				handle:StepAt(SplatWipe.coverTime() + SplatWipe.Hold + InkSplat.scaled(0.05))
				t.expect(part(gui, "Hole").Visible).toBe(true)
				handle:StepAt(SplatWipe.coverTime() + 5)]==],
	[==[				handle:StepAt(OpenWipe.coverTime() * 0.5)
				t.expect(covered).toBe(0)
				-- covered: the screen goes up; no beat here (Hold 0): the hole starts opening on it
				handle:StepAt(coverAt())
				t.expect(covered).toBe(1)
				t.expect(revealed).toBe(1)
				t.expect(handle:GetPhase()).toBe("Clearing")
				handle:StepAt(coverAt() + SplatWipe.Hold + InkSplat.scaled(0.05) / OpenWipe.speed())
				t.expect(part(gui, "Hole").Visible).toBe(true)
				handle:StepAt(coverAt() + 5)]==]
)

replace(
	"\t\t\t\thandle:StepAt(SplatWipe.coverTime())\n\t\t\t\tt.expect(handle:GetPhase()).toBe(\"Covered\")",
	"\t\t\t\thandle:StepAt(coverAt())\n\t\t\t\tt.expect(handle:GetPhase()).toBe(\"Covered\")"
)

replace("\t\t\t\tfirst:StepAt(SplatWipe.coverTime())", "\t\t\t\tfirst:StepAt(coverAt())")

replace(
	[==[				t.expect(OpenWipe.Inspect().LastSkip).toBe("Off")
			end)
		end)
	end)
]==],
	[==[				t.expect(OpenWipe.Inspect().LastSkip).toBe("Off")
			end)
		end)

		-- (2026-11-06, user: "Opening should be a lot quicker"; reference/wipe_speed)
		t.it("plays at its Speed: covered at SPAWN's cover time / Speed, not before; a caller's Speed wins", function()
			local gui = screen()
			if gui == nil then
				return
			end
			for _, speed in { 1, 2, 3 } do
				withAttributes({ Speed = speed }, function()
					t.expect(OpenWipe.coverTime()).toBeCloseTo(SplatWipe.coverTime() / speed, 1e-9)
					local covered = 0
					OpenWipe.Open(gui, function()
						covered += 1
					end, nil, QUIET)
					local handle = OpenWipe.GetHandle() :: SplatWipe.Handle
					handle:StepAt(SplatWipe.coverTime() / speed - 0.02)
					t.expect(covered).toBe(0)
					handle:StepAt(SplatWipe.coverTime() / speed + 1e-6)
					t.expect(covered).toBe(1)
				end)
			end
			withAttributes({ Speed = 3 }, function()
				OpenWipe.Open(gui, function() end, nil, { Manual = true, Hold = 0, Sound = false, Speed = 1 })
				local handle = OpenWipe.GetHandle() :: SplatWipe.Handle
				handle:StepAt(SplatWipe.coverTime() / 3 + 1e-6)
				t.expect(handle:IsCovered()).toBe(false)
			end)
		end)
	end)
]==]
)

game:GetService("ScriptEditorService"):UpdateSourceAsync(spec, function()
	return src
end)
local h = 0
local s = spec.Source
for i = 1, #s do
	h = (h * 31 + string.byte(s, i)) % 4294967296
end
return "OpenWipe.spec " .. #s .. " " .. h
