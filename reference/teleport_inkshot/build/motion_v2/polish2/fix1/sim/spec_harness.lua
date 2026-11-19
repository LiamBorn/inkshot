-- polish 2 fix round 1 (copied from polish fix round 2): runs spec test bodies (sim/spec_tests.lua) against a MapCamera module from source, with
-- the spec's own helpers (copied) and a minimal TestKit, to time it and to check it catches round 1's seed.
-- loadstring(src)()(MapCamera, MapCursor, MAP, CameraConfig, testText) -> { passed, failed, messages, seconds }
local STAGES = {
	{ Name = "Tidewater", MinX = -100, MaxX = 100, MinZ = -176, MaxZ = 176, FloorY = 0, RoofY = 20 },
	{ Name = "TestArena", MinX = -68, MaxX = 68, MinZ = -100, MaxZ = 100, FloorY = 2, RoofY = 24 },
	{ Name = "Wide", MinX = -220, MaxX = 220, MinZ = -60, MaxZ = 60, FloorY = -4, RoofY = 30 },
}
local function stageOf(entry)
	return { MinX = entry.MinX, MaxX = entry.MaxX, MinZ = entry.MinZ, MaxZ = entry.MaxZ, FloorY = entry.FloorY, RoofY = entry.RoofY }
end
local function turnBetween(a, b)
	local _, _, _, r00, r01, r02, r10, r11, r12, r20, r21, r22 = a.Rotation:ToObjectSpace(b.Rotation):GetComponents()
	return math.atan2(Vector3.new(r21 - r12, r02 - r20, r10 - r01).Magnitude / 2, (r00 + r11 + r22 - 1) / 2)
end
local function spinBetween(a, b)
	local _, _, _, r00, r01, r02, r10, r11, r12, r20, r21, r22 = (b.Rotation * a.Rotation:Inverse()):GetComponents()
	local v = Vector3.new(r21 - r12, r02 - r20, r10 - r01) / 2
	local s = v.Magnitude
	if s < 1e-12 then
		return Vector3.zero
	end
	return v * (math.atan2(s, (r00 + r11 + r22 - 1) / 2) / s)
end
local function gameplayFacing(spot, headingDeg, pitchDeg)
	local h = math.rad(headingDeg)
	local p = math.rad(pitchDeg or -12)
	local flat = Vector3.new(-math.sin(h), 0, -math.cos(h))
	local eye = spot + Vector3.new(0, 5, 0) - flat * 11
	return CFrame.lookAt(eye, eye + flat * math.cos(p) + Vector3.new(0, math.sin(p), 0))
end

return function(MapCamera, MapCursor, MAP, CameraConfig, testText)
	local report = { passed = 0, failed = 0, messages = {}, seconds = 0 }
	local t = {}
	function t.fail(message)
		error("FAIL: " .. tostring(message), 0)
	end
	function t.expect(value)
		return {
			toBe = function(expected)
				if value ~= expected then
					error(string.format("FAIL: expected %s to be %s", tostring(value), tostring(expected)), 0)
				end
			end,
			toBeCloseTo = function(expected, eps)
				if math.abs(value - expected) > (eps or 1e-3) then
					error(string.format("FAIL: expected %s to be close to %s", tostring(value), tostring(expected)), 0)
				end
			end,
		}
	end
	function t.it(name, fn)
		local t0 = os.clock()
		local ok, err = pcall(fn)
		report.seconds += os.clock() - t0
		if ok then
			report.passed += 1
		else
			report.failed += 1
			table.insert(report.messages, name .. ": " .. tostring(err))
		end
	end
	local chunk, err = loadstring("local t, MapCamera, MapCursor, MAP, CameraConfig, stageOf, STAGES, gameplayFacing, turnBetween, spinBetween = ...\n" .. testText)
	if not chunk then
		error(err)
	end
	chunk(t, MapCamera, MapCursor, MAP, CameraConfig, stageOf, STAGES, gameplayFacing, turnBetween, spinBetween)
	return report
end
