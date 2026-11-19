--!strict
-- Rate limiting and voice caps: MinGap merge window, per-cue Max (oldest stolen), global one-shot
-- and loop caps (VoiceAllocator, INKWAVE AudioEngine.play / loop).

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local VoiceAllocator = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.AudioController.VoiceAllocator)

local function newAllocator(maxVoices: number?, maxLoops: number?)
	return VoiceAllocator.new({
		MaxVoices = maxVoices or 48,
		MaxLoops = maxLoops or 24,
		DefaultMax = 6,
		DefaultMinGap = 0.018,
	})
end

return function(t: TestKit.Context)
	t.describe("MinGap (rate limiting)", function()
		t.it("drops the same cue inside its gap and allows it after (hit marker 0.06 s)", function()
			local allocator = newAllocator()
			local rules = { Max = 4, MinGap = 0.06 }
			t.expect(allocator:Admit("HitMarker", rules, 10, false).Allowed).toBe(true)
			allocator:Add(1, "HitMarker", 10, false)
			local refused = allocator:Admit("HitMarker", rules, 10.05, false)
			t.expect(refused.Allowed).toBe(false)
			t.expect(refused.Reason).toBe("MinGap")
			t.expect(allocator:Admit("HitMarker", rules, 10.061, false).Allowed).toBe(true)
		end)

		t.it("a burst of 20 plays within 0.1 s gives at most two admissions at a 0.06 s gap", function()
			local allocator = newAllocator()
			local admitted = 0
			for i = 0, 19 do
				local now = 5 + i * 0.005
				if allocator:Admit("HitMarker", { MinGap = 0.06 }, now, false).Allowed then
					admitted += 1
					allocator:Add(i + 1, "HitMarker", now, false)
				end
			end
			t.expect(admitted).toBe(2)
		end)

		t.it("gaps are per cue and fall back to the default", function()
			local allocator = newAllocator()
			t.expect(allocator:Admit("SplatSmall", {}, 1, false).Allowed).toBe(true)
			t.expect(allocator:Admit("Hurt", {}, 1, false).Allowed).toBe(true) -- another cue
			t.expect(allocator:Admit("SplatSmall", {}, 1.01, false).Allowed).toBe(false) -- default 0.018
			t.expect(allocator:Admit("SplatSmall", {}, 1.02, false).Allowed).toBe(true)
		end)

		t.it("loops have no gap", function()
			local allocator = newAllocator()
			t.expect(allocator:Admit("SwimLoop", { MinGap = 1 }, 1, true).Allowed).toBe(true)
			allocator:Add(1, "SwimLoop", 1, true)
			t.expect(allocator:Admit("SwimLoop", { MinGap = 1 }, 1, true).Allowed).toBe(true)
		end)
	end)

	t.describe("voice caps", function()
		t.it("steals the oldest voice of a cue beyond its Max", function()
			local allocator = newAllocator()
			local rules = { Max = 2, MinGap = 0 }
			for id = 1, 2 do
				t.expect(allocator:Admit("SplatBig", rules, id, false).Stolen).toEqual({})
				allocator:Add(id, "SplatBig", id, false)
			end
			local third = allocator:Admit("SplatBig", rules, 3, false)
			t.expect(third.Allowed).toBe(true)
			t.expect(third.Stolen).toEqual({ 1 })
			t.expect(allocator:Has(1)).toBe(false)
			allocator:Add(3, "SplatBig", 3, false)
			t.expect(allocator:Count("SplatBig")).toBe(2)
		end)

		t.it("keeps the global one-shot cap by stealing the globally oldest", function()
			local allocator = newAllocator(3)
			local cues = { "A", "B", "C" }
			for id, cue in cues do
				allocator:Admit(cue, { MinGap = 0 }, id, false)
				allocator:Add(id, cue, id, false)
			end
			local fourth = allocator:Admit("D", { MinGap = 0 }, 4, false)
			t.expect(fourth.Stolen).toEqual({ 1 })
			allocator:Add(4, "D", 4, false)
			t.expect(allocator:Count(nil, false)).toBe(3)
		end)

		t.it("ties on start time steal the earlier registration", function()
			local allocator = newAllocator(2)
			allocator:Add(7, "A", 1, false)
			allocator:Add(8, "B", 1, false)
			t.expect(allocator:Admit("C", { MinGap = 0 }, 1, false).Stolen).toEqual({ 7 })
		end)

		t.it("loops and one-shots have separate caps and never steal each other", function()
			local allocator = newAllocator(2, 1)
			allocator:Add(1, "Music", 0, true)
			allocator:Add(2, "A", 0, false)
			allocator:Add(3, "B", 0, false)
			local shot = allocator:Admit("C", { MinGap = 0 }, 1, false)
			t.expect(shot.Stolen).toEqual({ 2 })
			t.expect(allocator:Has(1)).toBe(true)
			local loop = allocator:Admit("Rain", {}, 1, true)
			t.expect(loop.Stolen).toEqual({ 1 })
			t.expect(allocator:Has(3)).toBe(true)
		end)

		t.it("Remove frees a slot; Clear forgets everything including gaps", function()
			local allocator = newAllocator()
			allocator:Admit("A", { Max = 1, MinGap = 5 }, 1, false)
			allocator:Add(1, "A", 1, false)
			t.expect(allocator:Remove(1)).toBe(true)
			t.expect(allocator:Remove(1)).toBe(false)
			t.expect(allocator:Admit("A", { Max = 1, MinGap = 5 }, 2, false).Allowed).toBe(false)
			allocator:Clear()
			t.expect(allocator:Admit("A", { Max = 1, MinGap = 5 }, 2, false).Allowed).toBe(true)
			t.expect(allocator:Count()).toBe(0)
		end)
	end)

	t.it("rejects a missing options table", function()
		t.expect(function()
			VoiceAllocator.new(nil :: any)
		end).toThrow("options")
	end)
end
