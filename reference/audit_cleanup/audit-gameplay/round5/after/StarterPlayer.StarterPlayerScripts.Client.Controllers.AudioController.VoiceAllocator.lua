--!strict
--[[
	VoiceAllocator — the voice-count and rate rules of AudioController as pure bookkeeping (INKWAVE
	AudioEngine.play / loop):

	  * MinGap: the same one-shot cue again within `MinGap` seconds collapses into the first one
	    (8 droplets landing together = one splat); loops have no gap.
	  * Max: at most `Max` voices of one cue; a new one steals the OLDEST voice of that cue.
	  * MaxVoices: at most this many one-shots in total; beyond it the globally oldest is stolen.
	  * MaxLoops: the same for loops (loops never steal one-shots and vice versa).
	  * (audit 2026-11-13, client_gameplay#57/#58) Kept voices (Add's `keep`: AudioController's switch VoicePriority
	    marks the player's own 2D voices) are never stolen for a voice that is not kept itself; HasRoom tells whether a
	    new voice would start without stealing (a stolen loop is restarted only then).

	The allocator only decides; the caller stops the voices it returns in `Stolen` and registers the
	new one with `Add`. Ids are the caller's (any unique number per voice).
	Owner: Chat 19.
]]

export type CueRules = {
	Max: number?,
	MinGap: number?,
}

export type Options = {
	MaxVoices: number,
	MaxLoops: number,
	DefaultMax: number,
	DefaultMinGap: number,
}

export type Admission = {
	Allowed: boolean,
	Reason: string?, -- "MinGap" when refused
	Stolen: { number }, -- voice ids the caller must stop now (already removed from the allocator)
}

type Entry = { Id: number, Cue: string, StartedAt: number, Loop: boolean, Order: number, Keep: boolean? }

export type VoiceAllocator = {
	Admit: (self: VoiceAllocator, cue: string, rules: CueRules, now: number, loop: boolean, keep: boolean?) -> Admission,
	Add: (self: VoiceAllocator, id: number, cue: string, now: number, loop: boolean, keep: boolean?) -> (),
	HasRoom: (self: VoiceAllocator, cue: string, rules: CueRules, loop: boolean) -> boolean,
	Remove: (self: VoiceAllocator, id: number) -> boolean,
	Has: (self: VoiceAllocator, id: number) -> boolean,
	Count: (self: VoiceAllocator, cue: string?, loop: boolean?) -> number,
	Clear: (self: VoiceAllocator) -> (),
	_options: Options,
	_entries: { [number]: Entry },
	_lastPlay: { [string]: number },
	_order: number,
}

local VoiceAllocator = {}
VoiceAllocator.__index = VoiceAllocator

local function positive(value: any, fallback: number): number
	if type(value) ~= "number" or value ~= value or value <= 0 then
		return fallback
	end
	return value
end

function VoiceAllocator.new(options: Options): VoiceAllocator
	if type(options) ~= "table" then
		error("VoiceAllocator.new: options must be a table", 2)
	end
	local self = setmetatable({}, VoiceAllocator) :: any
	self._options = {
		MaxVoices = math.max(1, math.floor(positive(options.MaxVoices, 48))),
		MaxLoops = math.max(1, math.floor(positive(options.MaxLoops, 24))),
		DefaultMax = math.max(1, math.floor(positive(options.DefaultMax, 6))),
		DefaultMinGap = math.max(0, if type(options.DefaultMinGap) == "number" then options.DefaultMinGap else 0.018),
	}
	self._entries = {}
	self._lastPlay = {}
	self._order = 0
	return self :: VoiceAllocator
end

-- Oldest entry matching the filter, excluding ids already chosen. (audit 2026-11-13, client_gameplay#57) A kept entry
-- is only chosen when nothing else matches and `takeKept` is true (a kept newcomer may replace its own kind).
local function oldest(self: VoiceAllocator, cue: string?, loop: boolean, exclude: { [number]: boolean }, takeKept: boolean?): Entry?
	local best: Entry? = nil
	local bestKept: Entry? = nil
	for _, entry in self._entries do
		if entry.Loop == loop and (cue == nil or entry.Cue == cue) and not exclude[entry.Id] then
			if entry.Keep then
				local kept = bestKept
				if kept == nil or entry.StartedAt < kept.StartedAt or (entry.StartedAt == kept.StartedAt and entry.Order < kept.Order) then
					bestKept = entry
				end
			elseif
				best == nil
				or entry.StartedAt < best.StartedAt
				or (entry.StartedAt == best.StartedAt and entry.Order < best.Order)
			then
				best = entry
			end
		end
	end
	if best == nil and takeKept then
		return bestKept
	end
	return best
end

local function countWhere(self: VoiceAllocator, cue: string?, loop: boolean, exclude: { [number]: boolean }): number
	local n = 0
	for _, entry in self._entries do
		if entry.Loop == loop and (cue == nil or entry.Cue == cue) and not exclude[entry.Id] then
			n += 1
		end
	end
	return n
end

function VoiceAllocator.Admit(self: VoiceAllocator, cue: string, rules: CueRules, now: number, loop: boolean, keep: boolean?): Admission
	local options = self._options
	if not loop then
		local gap = if type(rules.MinGap) == "number" and rules.MinGap >= 0 then rules.MinGap else options.DefaultMinGap
		local last = self._lastPlay[cue]
		if last ~= nil and now >= last and now - last < gap then
			return { Allowed = false, Reason = "MinGap", Stolen = {} }
		end
	end

	local stolen: { number } = {}
	local chosen: { [number]: boolean } = {}
	local perCue = math.max(1, math.floor(positive(rules.Max, options.DefaultMax)))
	while countWhere(self, cue, loop, chosen) >= perCue do
		local victim = oldest(self, cue, loop, chosen, keep == true)
		if victim == nil then
			break
		end
		chosen[victim.Id] = true
		table.insert(stolen, victim.Id)
	end
	local cap = if loop then options.MaxLoops else options.MaxVoices
	while countWhere(self, nil, loop, chosen) >= cap do
		local victim = oldest(self, nil, loop, chosen, keep == true)
		if victim == nil then
			break
		end
		chosen[victim.Id] = true
		table.insert(stolen, victim.Id)
	end
	for _, id in stolen do
		self._entries[id] = nil
	end
	if not loop then
		self._lastPlay[cue] = now
	end
	return { Allowed = true, Reason = nil, Stolen = stolen }
end

function VoiceAllocator.Add(self: VoiceAllocator, id: number, cue: string, now: number, loop: boolean, keep: boolean?)
	self._order += 1
	self._entries[id] = { Id = id, Cue = cue, StartedAt = now, Loop = loop, Order = self._order, Keep = if keep then true else nil }
end

-- (audit 2026-11-13, Round 5, client_gameplay#58) Whether a new voice of `cue` would start without stealing one: its
-- own Max and the loop / one-shot cap both have room (MinGap is not checked).
function VoiceAllocator.HasRoom(self: VoiceAllocator, cue: string, rules: CueRules, loop: boolean): boolean
	local options = self._options
	local perCue = math.max(1, math.floor(positive(rules.Max, options.DefaultMax)))
	local cap = if loop then options.MaxLoops else options.MaxVoices
	local none: { [number]: boolean } = {}
	return countWhere(self, cue, loop, none) < perCue and countWhere(self, nil, loop, none) < cap
end

function VoiceAllocator.Remove(self: VoiceAllocator, id: number): boolean
	if self._entries[id] == nil then
		return false
	end
	self._entries[id] = nil
	return true
end

function VoiceAllocator.Has(self: VoiceAllocator, id: number): boolean
	return self._entries[id] ~= nil
end

-- Active voices (optionally of one cue, optionally only loops / only one-shots).
function VoiceAllocator.Count(self: VoiceAllocator, cue: string?, loop: boolean?): number
	local n = 0
	for _, entry in self._entries do
		if (cue == nil or entry.Cue == cue) and (loop == nil or entry.Loop == loop) then
			n += 1
		end
	end
	return n
end

function VoiceAllocator.Clear(self: VoiceAllocator)
	table.clear(self._entries)
	table.clear(self._lastPlay)
end

return VoiceAllocator
