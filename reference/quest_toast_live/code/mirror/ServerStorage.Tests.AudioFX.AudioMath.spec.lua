--!strict
-- Volume / bus maths, pitch variation, the music duck envelope and roll-off culling (AudioMath).

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local AudioMath = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.AudioController.AudioMath)

local GAINS = { Master = 1, SFX = 1, UI = 0.9, Music = 0.45 }

return function(t: TestKit.Context)
	t.describe("taper", function()
		t.it("maps 0 -> 0, 1 -> 1 and follows v^1.5 in between (INKWAVE)", function()
			t.expect(AudioMath.taper(0, 1.5)).toBe(0)
			t.expect(AudioMath.taper(1, 1.5)).toBe(1)
			t.expect(AudioMath.taper(0.25, 1.5)).toBeCloseTo(0.125, 1e-9)
			t.expect(AudioMath.taper(0.8, 1.5)).toBeCloseTo(0.8 ^ 1.5, 1e-9)
		end)

		t.it("clamps out-of-range and non-finite input", function()
			t.expect(AudioMath.taper(2, 1.5)).toBe(1)
			t.expect(AudioMath.taper(-1, 1.5)).toBe(0)
			t.expect(AudioMath.taper(0 / 0, 1.5)).toBe(0)
			t.expect(AudioMath.taper(math.huge, 1.5)).toBe(0)
			t.expect(AudioMath.taper(0.5, 0)).toBe(0.5) -- a bad exponent falls back to linear
		end)
	end)

	t.describe("busVolumes", function()
		local defaults = { MasterVolume = 0.8, SfxVolume = 0.85, MusicVolume = 0.6 }

		t.it("nested: Master carries MasterVolume, the children their own setting x gain", function()
			local v = AudioMath.busVolumes(defaults, GAINS, 1, 1.5, true)
			t.expect(v.Master).toBeCloseTo(0.8 ^ 1.5, 1e-9)
			t.expect(v.SFX).toBeCloseTo(0.85 ^ 1.5, 1e-9)
			t.expect(v.UI).toBeCloseTo(0.85 ^ 1.5 * 0.9, 1e-9)
			t.expect(v.Music).toBeCloseTo(0.6 ^ 1.5 * 0.45, 1e-9)
		end)

		t.it("flat: MasterVolume is folded into every bus and Master stays at its gain", function()
			local v = AudioMath.busVolumes(defaults, GAINS, 1, 1.5, false)
			local master = 0.8 ^ 1.5
			t.expect(v.Master).toBe(1)
			t.expect(v.SFX).toBeCloseTo(0.85 ^ 1.5 * master, 1e-9)
			t.expect(v.Music).toBeCloseTo(0.6 ^ 1.5 * 0.45 * master, 1e-9)
		end)

		t.it("the same effective volume either way (master x bus)", function()
			local nested = AudioMath.busVolumes(defaults, GAINS, 0.7, 1.5, true)
			local flat = AudioMath.busVolumes(defaults, GAINS, 0.7, 1.5, false)
			t.expect(nested.Master * nested.SFX).toBeCloseTo(flat.Master * flat.SFX, 1e-9)
			t.expect(nested.Master * nested.UI).toBeCloseTo(flat.Master * flat.UI, 1e-9)
			t.expect(nested.Master * nested.Music).toBeCloseTo(flat.Master * flat.Music, 1e-9)
		end)

		t.it("the duck only lowers the music bus", function()
			local plain = AudioMath.busVolumes(defaults, GAINS, 1, 1.5, true)
			local ducked = AudioMath.busVolumes(defaults, GAINS, 0.55, 1.5, true)
			t.expect(ducked.Music).toBeCloseTo(plain.Music * 0.55, 1e-9)
			t.expect(ducked.SFX).toBe(plain.SFX)
			t.expect(ducked.UI).toBe(plain.UI)
		end)

		t.it("muting a setting silences only its bus; master 0 silences everything", function()
			local muted = AudioMath.busVolumes({ MasterVolume = 1, SfxVolume = 0, MusicVolume = 1 }, GAINS, 1, 1.5, true)
			t.expect(muted.SFX).toBe(0)
			t.expect(muted.UI).toBe(0)
			t.expect(muted.Music).toBeGreaterThan(0)
			local off = AudioMath.busVolumes({ MasterVolume = 0, SfxVolume = 1, MusicVolume = 1 }, GAINS, 1, 1.5, false)
			t.expect(off.SFX).toBe(0)
			t.expect(off.Music).toBe(0)
		end)
	end)

	t.describe("voiceVolume", function()
		t.it("multiplies cue gain, sample level, call volume and output gain", function()
			t.expect(AudioMath.voiceVolume(0.42, 1.5, 0.8, 1.6)).toBeCloseTo(0.42 * 1.5 * 0.8 * 1.6, 1e-9)
			t.expect(AudioMath.voiceVolume(0.5, 1, nil, 1)).toBe(0.5) -- no call volume = 1
		end)

		t.it("clamps to Roblox's 0..10 and ignores negative or non-finite input", function()
			t.expect(AudioMath.voiceVolume(5, 5, 5, 5)).toBe(10)
			t.expect(AudioMath.voiceVolume(0.5, 1, -2, 1)).toBe(0)
			t.expect(AudioMath.voiceVolume(0 / 0, 1, 1, 1)).toBe(0)
		end)
	end)

	t.describe("pitch", function()
		t.it("is base x call pitch at the middle of the jitter range", function()
			t.expect(AudioMath.pitch(1.1, 0.9, 0.06, 0.5)).toBeCloseTo(0.99, 1e-9)
		end)

		t.it("varies by at most +-jitter", function()
			t.expect(AudioMath.pitch(1, nil, 0.07, 0)).toBeCloseTo(0.93, 1e-9)
			t.expect(AudioMath.pitch(1, nil, 0.07, 1)).toBeCloseTo(1.07, 1e-9)
			local rng = Random.new(19)
			for _ = 1, 200 do
				local p = AudioMath.pitch(1, 1, 0.05, rng:NextNumber())
				t.expect(p >= 0.95 - 1e-9 and p <= 1.05 + 1e-9).toBe(true)
			end
		end)

		t.it("never goes below 0.05", function()
			t.expect(AudioMath.pitch(0.01, 0.01, 0, 0.5)).toBe(0.05)
			t.expect(AudioMath.pitch(1, -3, 0, 0.5)).toBe(0.05)
		end)
	end)

	t.describe("duck envelope", function()
		local ATTACK, RELEASE = 0.08, 0.6

		t.it("no duck = gain 1", function()
			t.expect(AudioMath.duckGain(nil, 10, ATTACK, RELEASE)).toBe(1)
		end)

		t.it("attacks over 0.08 s, holds, then releases over 0.6 s (INKWAVE duck(0.45, 2.2))", function()
			local state = AudioMath.duck(nil, 100, 0.45, 2.2, ATTACK, RELEASE)
			t.expect(state.Target).toBeCloseTo(0.55, 1e-9)
			t.expect(AudioMath.duckGain(state, 100, ATTACK, RELEASE)).toBe(1)
			t.expect(AudioMath.duckGain(state, 100.04, ATTACK, RELEASE)).toBeCloseTo(0.775, 1e-6)
			t.expect(AudioMath.duckGain(state, 101, ATTACK, RELEASE)).toBeCloseTo(0.55, 1e-9)
			t.expect(state.HoldUntil).toBeCloseTo(102.28, 1e-9)
			t.expect(AudioMath.duckGain(state, 102.58, ATTACK, RELEASE)).toBeCloseTo(0.775, 1e-6)
			t.expect(AudioMath.duckGain(state, 103, ATTACK, RELEASE)).toBe(1)
			t.expect(AudioMath.duckFinished(state, 102.8, RELEASE)).toBe(false)
			t.expect(AudioMath.duckFinished(state, 102.9, RELEASE)).toBe(true)
		end)

		t.it("an overlapping duck keeps the deeper target, the later end and continuity", function()
			local first = AudioMath.duck(nil, 0, 0.6, 2, ATTACK, RELEASE)
			local before = AudioMath.duckGain(first, 1, ATTACK, RELEASE)
			local second = AudioMath.duck(first, 1, 0.3, 0.5, ATTACK, RELEASE)
			t.expect(second.Target).toBeCloseTo(0.4, 1e-9) -- deeper of 0.4 and 0.7
			t.expect(second.HoldUntil).toBeCloseTo(first.HoldUntil, 1e-9) -- the later end
			t.expect(AudioMath.duckGain(second, 1, ATTACK, RELEASE)).toBeCloseTo(before, 1e-9)
		end)

		t.it("a duck after the previous one ended starts fresh", function()
			local first = AudioMath.duck(nil, 0, 0.6, 1, ATTACK, RELEASE)
			local second = AudioMath.duck(first, 10, 0.2, 1, ATTACK, RELEASE)
			t.expect(second.Target).toBeCloseTo(0.8, 1e-9)
			t.expect(second.StartValue).toBe(1)
		end)
	end)

	t.describe("attenuation", function()
		t.it("is 1 inside the min distance, 0 at or beyond the max", function()
			t.expect(AudioMath.attenuation(5, 12, 240)).toBe(1)
			t.expect(AudioMath.attenuation(240, 12, 240)).toBe(0)
			t.expect(AudioMath.attenuation(500, 12, 240)).toBe(0)
		end)

		t.it("falls off with distance (inverse, tapered)", function()
			local near = AudioMath.attenuation(24, 12, 240)
			local far = AudioMath.attenuation(120, 12, 240)
			t.expect(near).toBeCloseTo(0.5, 1e-9)
			t.expect(far).toBeLessThan(near)
			t.expect(far).toBeGreaterThan(0)
		end)
	end)

	t.describe("smooth", function()
		t.it("approaches the target frame-rate independently", function()
			local oneStep = AudioMath.smooth(0, 1, 10, 0.1)
			local twoSteps = AudioMath.smooth(AudioMath.smooth(0, 1, 10, 0.05), 1, 10, 0.05)
			t.expect(oneStep).toBeCloseTo(twoSteps, 1e-9)
			t.expect(AudioMath.smooth(0.3, 0.3, 10, 1)).toBe(0.3)
		end)
	end)
end
