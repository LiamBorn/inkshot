--!strict
--[[
	HitHistory — per-combatant history of server-observed hurtboxes for lag compensation.

	Every server frame ProjectileService records each combatant's feet position, hurtbox height and
	alive flag at workspace:GetServerTimeNow(). Hit tests for a shot fired by a player with latency
	sample the victims at (step time - view delay), capped by NetworkConfig.MaxLagCompensation.

		HitHistory.new(duration): History
		history:Record(id, time, feet, height, alive)
		history:Sample(id, time): Sample?        -- feet interpolated; height/alive of the earlier sample
		history:GetLatest(id): Sample?
		history:MinChestDistance(id, point, fromTime, toTime, chestHeight): number?
		history:GetIds(): { number }
		history:Remove(id) / history:Clear()
	Times outside the recorded span clamp to the oldest/newest sample (no extrapolation).
	Owner: Chat 07.
]]

export type Sample = {
	Time: number,
	Feet: Vector3,
	Height: number,
	Alive: boolean,
}

type Track = {
	Samples: { Sample },
	First: number, -- index of the oldest live sample
}

local COMPACT_AFTER = 64

local HitHistory = {}
HitHistory.__index = HitHistory

type Fields = {
	_duration: number,
	_tracks: { [number]: Track },
}

export type History = typeof(setmetatable({} :: Fields, HitHistory))

function HitHistory.new(duration: number): History
	if type(duration) ~= "number" or not (duration > 0) then
		error("HitHistory.new: duration must be a number > 0", 2)
	end
	return setmetatable({ _duration = duration, _tracks = {} } :: Fields, HitHistory)
end

function HitHistory.Record(self: History, id: number, time: number, feet: Vector3, height: number, alive: boolean)
	local track = self._tracks[id]
	if track == nil then
		track = { Samples = {}, First = 1 }
		self._tracks[id] = track
	end
	local samples = track.Samples
	local last = samples[#samples]
	if last ~= nil and time <= last.Time then
		-- Same frame (or a clock step backwards): replace the newest sample.
		samples[#samples] = { Time = last.Time, Feet = feet, Height = height, Alive = alive }
	else
		table.insert(samples, { Time = time, Feet = feet, Height = height, Alive = alive })
	end
	-- Drop samples older than the window, keeping one before it so interpolation stays possible.
	local cutoff = time - self._duration
	local first = track.First
	while first < #samples and samples[first + 1].Time <= cutoff do
		first += 1
	end
	if first > COMPACT_AFTER then
		local kept = table.move(samples, first, #samples, 1, {})
		track.Samples = kept
		first = 1
	end
	track.First = first
end

function HitHistory.GetLatest(self: History, id: number): Sample?
	local track = self._tracks[id]
	if track == nil then
		return nil
	end
	return track.Samples[#track.Samples]
end

function HitHistory.Sample(self: History, id: number, time: number): Sample?
	local track = self._tracks[id]
	if track == nil then
		return nil
	end
	local samples = track.Samples
	local last = #samples
	local first = track.First
	if last < first then
		return nil
	end
	if time >= samples[last].Time then
		return samples[last]
	end
	if time <= samples[first].Time then
		return samples[first]
	end
	-- Binary search for the last sample at or before `time`.
	local low, high = first, last
	while high - low > 1 do
		local mid = (low + high) // 2
		if samples[mid].Time <= time then
			low = mid
		else
			high = mid
		end
	end
	local a, b = samples[low], samples[high]
	local span = b.Time - a.Time
	local alpha = if span > 1e-9 then (time - a.Time) / span else 0
	return {
		Time = time,
		Feet = a.Feet:Lerp(b.Feet, alpha),
		Height = a.Height,
		Alive = a.Alive,
	}
end

--[[
	Smallest distance from `point` to the combatant's chest (feet + chestHeight) over
	[fromTime, toTime] (both ends interpolated, every recorded sample in between). nil = no history.
]]
function HitHistory.MinChestDistance(
	self: History,
	id: number,
	point: Vector3,
	fromTime: number,
	toTime: number,
	chestHeight: number
): number?
	local startSample = self:Sample(id, fromTime)
	local endSample = self:Sample(id, toTime)
	if startSample == nil or endSample == nil then
		return nil
	end
	local lift = Vector3.new(0, chestHeight, 0)
	local best = math.min((startSample.Feet + lift - point).Magnitude, (endSample.Feet + lift - point).Magnitude)
	local track = self._tracks[id]
	local samples = track.Samples
	for index = track.First, #samples do
		local sample = samples[index]
		if sample.Time > fromTime and sample.Time < toTime then
			local distance = (sample.Feet + lift - point).Magnitude
			if distance < best then
				best = distance
			end
		end
	end
	return best
end

--[[
	Chat 24B (W1): the smallest `score(feet)` over [fromTime, toTime] (both ends interpolated, every
	recorded sample in between) and the feet that gave it. nil = no history.
]]
function HitHistory.BestFeet(
	self: History,
	id: number,
	fromTime: number,
	toTime: number,
	score: (feet: Vector3) -> number
): (number?, Vector3?)
	local startSample = self:Sample(id, fromTime)
	local endSample = self:Sample(id, toTime)
	if startSample == nil or endSample == nil then
		return nil, nil
	end
	local best, bestFeet = score(startSample.Feet), startSample.Feet
	local last = score(endSample.Feet)
	if last < best then
		best, bestFeet = last, endSample.Feet
	end
	local track = self._tracks[id]
	local samples = track.Samples
	for index = track.First, #samples do
		local sample = samples[index]
		if sample.Time > fromTime and sample.Time < toTime then
			local value = score(sample.Feet)
			if value < best then
				best, bestFeet = value, sample.Feet
			end
		end
	end
	return best, bestFeet
end

function HitHistory.GetIds(self: History): { number }
	local ids: { number } = {}
	for id in self._tracks do
		table.insert(ids, id)
	end
	table.sort(ids)
	return ids
end

function HitHistory.Remove(self: History, id: number)
	self._tracks[id] = nil
end

function HitHistory.Clear(self: History)
	table.clear(self._tracks)
end

return HitHistory
