--!strict
-- Titles render core, maths (titles build, helper B1, 2026-10-12; CONTRACT §3): TitleMath is engine.js bit for bit,
-- so every seed lands where the preview videos put it. Expected values computed with node from engine.js.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local M = require(StarterPlayer.StarterPlayerScripts.Client.UI.Titles.TitleMath)

local HASHES: { { any } } = {
	{ { 0 }, 0.83393332571722567 },
	{ { 1 }, 0.61592573812231421 },
	{ { 31, 5 }, 0.31696042232215405 },
	{ { 72, 3, 7 }, 0.17759040486998856 },
	{ { 88, 12, 3, 5 }, 0.48692966066300869 },
	{ { 1, 2, 3, 4 }, 0.044659924926236272 },
	{ { -5, 2 }, 0.88403891609050333 },
	{ { 13, 7 }, 0.53103976440615952 },
	{ { 2147483647, -2147483648 }, 0.52918652095831931 },
	{ { 1e10, 3 }, 0.025449556065723300 },
	{ { 3.7, 2.2 }, 0.66407858370803297 },
	{ { 74, 9, 183 }, 0.81078971363604069 },
	{ { 1502, 15 }, 0.63511927728541195 },
}

-- boltPoints(0, 0, 100, 20, 88, 5, 0.42, 3) in engine.js
local BOLT = {
	{ 0, 0 },
	{ 11.045103, 7.327486 },
	{ 22.077682, 14.673815 },
	{ 35.352704, 16.303573 },
	{ 47.721576, 21.392119 },
	{ 62.408016, 22.239866 },
	{ 74.138297, 31.117404 },
	{ 84.573432, 19.753076 },
	{ 100, 20 },
}

return function(t: TestKit.Context)
	t.it("hashes exactly like engine.js (32-bit imul / >>> through bit32)", function()
		for _, case in HASHES do
			t.expect(M.hash(table.unpack(case[1]))).toBeCloseTo(case[2], 1e-15)
		end
		t.expect(M.hash(31, 5)).toBe(M.hash(31, 5, 0, 0))
	end)

	t.it("schedules events like eachEvent (FrostGlint twinkles at t = 5.4)", function()
		local seen = {}
		M.eachEvent(5.4, 33, 0.42, 0.75, 0.8, function(k, u)
			table.insert(seen, { k, u })
		end, 0.15)
		t.expect(#seen).toBe(1)
		t.expect(seen[1][1]).toBe(11)
		t.expect(seen[1][2]).toBeCloseTo(0.660307, 1e-5)
		local none = 0
		M.eachEvent(-1, 33, 0.42, 0.75, 0.8, function()
			none += 1
		end)
		t.expect(none).toBe(0)
	end)

	t.it("builds the same lightning as boltPoints", function()
		local pts = M.boltPoints(0, 0, 100, 20, 88, 5, 0.42, 3)
		t.expect(#pts).toBe(#BOLT)
		for i, p in pts do
			t.expect(p.X).toBeCloseTo(BOLT[i][1], 1e-3)
			t.expect(p.Y).toBeCloseTo(BOLT[i][2], 1e-3)
		end
	end)

	t.it("eases, springs and colours like engine.js", function()
		t.expect(M.E.outBack(0.3, 2.4)).toBeCloseTo(1.0098, 1e-9)
		t.expect(M.E.outElastic(0.4)).toBeCloseTo(1.03125, 1e-9)
		t.expect(M.springKick(0.3, 2.6, 6)).toBeCloseTo(-0.16237099045969108, 1e-9)
		t.expect(M.springKick(-0.1)).toBe(0)
		local c = M.HSV(0.37, 0.45, 1)
		t.expect(c.R * 255).toBeCloseTo(140.25, 1e-3) -- Color3 stores float32
		t.expect(c.G * 255).toBeCloseTo(255, 1e-3)
		t.expect(c.B * 255).toBeCloseTo(165.495, 1e-3)
		local stops = { { 0, M.hex("#000000") }, { 1, M.hex("#ffffff") } }
		t.expect(M.sampleSeq(stops, 0.25).R).toBeCloseTo(0.25, 1e-5)
		t.expect(#M.periodic(stops, 0.3)).toBe(20)
		t.expect(M.hex("#ff8a14")).toEqual(Color3.fromRGB(255, 138, 20))
		t.expect(M.solidLetters({ "g", "y", "A", " ", "b" })).toEqual({ 3, 5 })
	end)
end
