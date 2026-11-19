-- motion v2 polish 2: the mouse's look filter, before (Look's own springs + slew) vs after (Look.Mouse + slew).
-- loadstring(HttpService:GetAsync(".../polish2/sim/mouse2.lua"))()(M) -> text
local Http = game:GetService("HttpService")
return function(M: any): string
	local clip = Http:JSONDecode(Http:GetAsync("http://127.0.0.1:8872/polish2/sim/clip_cursor.json"))
	local T0 = clip.t[1]
	local function clipAt(time: number): Vector2
		local tt = T0 + time
		local n = #clip.t
		if tt <= clip.t[1] then
			return Vector2.new(clip.x[1], clip.y[1])
		end
		if tt >= clip.t[n] then
			return Vector2.new(clip.x[n], clip.y[n])
		end
		local i = math.floor((tt - clip.t[1]) / (clip.t[2] - clip.t[1])) + 1
		i = math.clamp(i, 1, n - 1)
		local f = (tt - clip.t[i]) / (clip.t[i + 1] - clip.t[i])
		return Vector2.new(clip.x[i] + (clip.x[i + 1] - clip.x[i]) * f, clip.y[i] + (clip.y[i + 1] - clip.y[i]) * f)
	end
	local function minjerk(u: number): number
		u = math.clamp(u, 0, 1)
		return u * u * u * (10 - 15 * u + 6 * u * u)
	end
	local out = {}
	local versions = { { "before (fix round 1 live: Look's own k256/c32/0.04 + slew)", M.load("arc") }, { "after (Look.Mouse k1024/c64/0 + slew)", M.load("after") } }
	for _, v in versions do
		local name, Cam = v[1], v[2]
		table.insert(out, "== " .. name)
		-- 1. the clip's own cursor trace (20 Hz, peak 2.1 units/s): lag of the bank behind the cursor's bank
		for _, fps in { 30, 60, 144 } do
			local rows = M.look(Cam, clipAt, fps, clip.t[#clip.t] - T0, "Mouse")
			local lag, rms = M.lag(rows, fps, 0.4)
			-- the RMS error to the cursor's own bank with no shift (what the eye sees as lag)
			local sum, n = 0, 0
			for _, row in rows do
				if row[1] >= 0.4 then
					sum += (row[2] - row[3]) ^ 2
					n += 1
				end
			end
			table.insert(out, string.format("clip cursor trace %3d fps: lag %.0f ms (fit RMS %.2f deg), RMS to the cursor's bank %.2f deg", fps, lag * 1000, rms, math.deg(math.sqrt(sum / n))))
		end
		-- 2. a sine sweep, 0.6 x sin(2 pi t / 2 s) (peak 1.9 units/s)
		for _, fps in { 60 } do
			local rows = M.look(Cam, function(time: number): Vector2
				return Vector2.new(0.6 * math.sin(math.pi * time), 0)
			end, fps, 4, "Mouse")
			local lag, rms = M.lag(rows, fps, 1)
			table.insert(out, string.format("sine sweep %d fps: lag %.0f ms (fit RMS %.3f deg)", fps, lag * 1000, rms))
		end
		-- 3. an edge-to-edge flick in 0.1 s: the rendered stage pose's peak turn speed, the bank's 90 / 99 % times, past
		for _, fps in { 30, 60, 144 } do
			local rows = M.look(Cam, function(time: number): Vector2
				return Vector2.new(-1 + 2 * minjerk(time / 0.1), 0)
			end, fps, 1.6, "Mouse")
			local full = rows[#rows][3]
			local start = -full
			local peak, t90, t99, past = 0, nil, nil, 0
			local lastSpeed, accel = nil, 0
			for _, row in rows do
				peak = math.max(peak, row[4])
				if lastSpeed ~= nil then
					accel = math.max(accel, math.abs(row[4] - lastSpeed) * fps)
				end
				lastSpeed = row[4]
				local part = (row[2] - start) / (full - start)
				past = math.max(past, part - 1)
				if t90 == nil and part >= 0.9 then
					t90 = row[1]
				end
				if t99 == nil and part >= 0.99 then
					t99 = row[1]
				end
			end
			table.insert(out, string.format("flick %3d fps: peak %.1f deg/s, accel %.0f deg/s^2, 90 %% at %.2f s, 99 %% at %.2f s, past the goal %.5f",
				fps, math.deg(peak), math.deg(accel), t90 or -1, t99 or -1, past))
		end
		-- 4. a +-3 px jitter (1920 px wide) every frame around x 0.3 (the slew passes it): the bank's peak to peak
		for _, fps in { 60, 144 } do
			local amp = 2 * 3 / 1920
			local rows = M.look(Cam, function(time: number): Vector2
				local frame = math.round(time * fps)
				return Vector2.new(0.3 + (if frame % 2 == 0 then amp else -amp), 0)
			end, fps, 2, "Mouse")
			local lo, hi, raw = math.huge, -math.huge, 0
			local turn = 0
			for _, row in rows do
				if row[1] >= 1 then
					lo = math.min(lo, row[2])
					hi = math.max(hi, row[2])
					turn = math.max(turn, row[4] / fps)
				end
			end
			raw = Cam.Look.Bank * 2 * amp
			table.insert(out, string.format("jitter +-3 px %3d fps: bank peak to peak %.4f deg (the cursor's own %.3f), worst frame-to-frame turn %.5f deg",
				fps, math.deg(hi - lo), math.deg(raw), math.deg(turn)))
		end
	end
	-- 5. the pad (unchanged: Look.Pad), for the record: the stick full right 0.6 s, released
	return table.concat(out, "\n")
end
