--!strict
--[[
	SuspicionModel — pure per-player suspicion scoring for SecurityService. No Roblox services, no
	clock of its own: every call takes `now` (seconds), so specs drive it deterministically.

		local model = SuspicionModel.new()                -- SecurityConfig, or a merged policy
		local entry = model:NewEntry(now)                 -- one per player, created on join
		local added, level, previous = model:Record(entry, "Movement.Speed", "Medium", now, pingMs)
		local level, previous = model:Refresh(entry, now) -- decay + level update without a report

	Rules (SecurityConfig documents the knobs):
	* weight = SeverityWeights[severity] * Classes[class].Multiplier, class from Classify(category);
	* scores decay exponentially with HalfLife;
	* burst collapse: per category, only the first Incidents.CountedReports reports of each
	  Incidents.Window add score;
	* lag-sensitive classes: x LagFactor(ping) and nothing during Lag.JoinGrace;
	* capped classes: one category never contributes more than the class Cap to the decayed score;
	* (2026-10-12, live fix) the non-evidence classes together never pass NonEvidenceCap of the decayed
	  score (Score - Hard), which sits below Throttle: lag alone reaches Watch at most;
	* a Promotable category that fills its incidents for Incidents.SustainWindows back-to-back
	  windows is a flood / a cheat, not lag: its reports then weigh as Integrity (evidence, uncapped);
	  (2026-10-12) never a category listed in LagArtefacts (latency keeps those going every window);
	* levels: up to the highest level whose Enter (and MinHard) is met; down only after MinDuration,
	  to the highest level whose Exit is still met.
	* (audit 2026-11-12, D4 / server_meta#7) a level with MinHardCategories (Kick) also needs that many evidence categories
	  (Entry.HardBy: each category's decayed evidence, counted at HardCategoryMin) unless a CertainCategories one has that
	  much: one rule's reports alone never kick.
	Owner: Chat 24.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only

export type Policy = SecurityConfig.Policy
export type Severity = SecurityConfig.Severity
export type ClassName = SecurityConfig.ClassName

export type Incident = {
	Start: number, -- first report of the current window
	Count: number, -- reports in the current window
	Streak: number, -- back-to-back filled windows before this one
	Contribution: number, -- this category's score, decayed to ContributionAt (class caps)
	ContributionAt: number,
}

export type Entry = {
	Score: number, -- total, decayed to `Updated`
	Hard: number, -- evidence part of Score, decayed to `Updated`
	Updated: number,
	Joined: number,
	Level: number, -- 0 = Clean, else an index into Policy.Levels
	LevelSince: number,
	Peak: number,
	PeakLevel: number,
	Total: number, -- reports received
	Counts: { [string]: number }, -- reports per category
	Incidents: { [string]: Incident },
	HardBy: { [string]: number }, -- (audit 2026-11-12, D4) each evidence category's share of Hard, decayed with it
}

export type CategoryCount = { Category: string, Count: number }

export type Snapshot = {
	Score: number,
	Hard: number,
	Level: number,
	LevelName: string,
	Peak: number,
	PeakLevel: string,
	Total: number,
	Top: { CategoryCount },
}

export type Model = {
	Policy: Policy,
	NewEntry: (self: Model, now: number) -> Entry,
	Reset: (self: Model, entry: Entry, now: number) -> (),
	Classify: (self: Model, category: string) -> ClassName,
	LagFactor: (self: Model, pingMs: number?) -> number,
	Decay: (self: Model, entry: Entry, now: number) -> (),
	Record: (self: Model, entry: Entry, category: string, severity: string, now: number, pingMs: number?) -> (number, number, number),
	Refresh: (self: Model, entry: Entry, now: number) -> (number, number),
	LevelName: (self: Model, level: number) -> string,
	LevelIndex: (self: Model, name: string) -> number?,
	Snapshot: (self: Model, entry: Entry, now: number, top: number?) -> Snapshot,
}

type ModelState = {
	Policy: Policy,
	_classes: { [string]: ClassName },
	_cachedClasses: number,
	_lagArtefacts: { [string]: boolean }, -- (2026-10-12) Policy.LagArtefacts as a set
}

local MAX_CACHED_CLASSES = 512 -- categories are server strings; the cap only guards against misuse
local EPSILON = 1e-4 -- scores below this are zero

local SuspicionModel = {}

--[[
	Deep-merges `overrides` onto `base` (dictionaries merge key by key, arrays and scalars replace).
	Used for spec / tuning overrides; the result is not frozen.
]]
function SuspicionModel.mergePolicy(base: Policy, overrides: { [string]: any }?): Policy
	local function isArray(value: any): boolean
		return type(value) == "table" and (#value > 0 or next(value) == nil)
	end
	local function merge(a: any, b: any): any
		if type(a) ~= "table" or type(b) ~= "table" or isArray(b) then
			return b
		end
		local out = table.clone(a)
		for key, value in b do
			out[key] = merge(a[key], value)
		end
		return out
	end
	if overrides == nil then
		return base
	end
	return merge(base, overrides) :: Policy
end

-- Raises a clear error for a policy that cannot work (bad overrides in specs or tuning).
function SuspicionModel.validatePolicy(policy: Policy)
	local function fail(message: string)
		error("SuspicionModel: invalid policy: " .. message, 3)
	end
	if type(policy.HalfLife) ~= "number" or not (policy.HalfLife > 0) then
		fail("HalfLife must be > 0")
	end
	for severity, weight in policy.SeverityWeights do
		if type(weight) ~= "number" or not (weight >= 0) then
			fail("SeverityWeights." .. tostring(severity) .. " must be >= 0")
		end
	end
	for name, class in policy.Classes do
		if type(class.Multiplier) ~= "number" or not (class.Multiplier >= 0) then
			fail("Classes." .. tostring(name) .. ".Multiplier must be >= 0")
		end
	end
	local function checkClass(className: string, where: string)
		if policy.Classes[className] == nil then
			fail(where .. " uses unknown class " .. tostring(className))
		end
	end
	checkClass(policy.DefaultClass, "DefaultClass")
	checkClass("Integrity", "flood promotion")
	for name, class in policy.Classes do
		if class.Cap ~= nil and not (type(class.Cap) == "number" and class.Cap >= 0) then
			fail("Classes." .. tostring(name) .. ".Cap must be >= 0")
		end
	end
	-- (2026-10-12, live fix) the total cap on non-evidence classes and the never-promoted categories
	local nonEvidenceCap: any = policy.NonEvidenceCap
	if nonEvidenceCap ~= nil and not (type(nonEvidenceCap) == "number" and nonEvidenceCap >= 0) then
		fail("NonEvidenceCap must be >= 0")
	end
	local lagArtefacts: any = policy.LagArtefacts
	if lagArtefacts ~= nil then
		if type(lagArtefacts) ~= "table" then
			fail("LagArtefacts must be a list of category ids")
		end
		for index, category in lagArtefacts do
			if type(category) ~= "string" or category == "" then
				fail("LagArtefacts[" .. tostring(index) .. "] must be a category id")
			end
		end
	end
	for category, className in policy.Categories do
		checkClass(className, "Categories." .. category)
	end
	for index, rule in policy.Prefixes do
		checkClass(rule.Class, "Prefixes[" .. index .. "]")
	end
	local incidents = policy.Incidents
	if not (incidents.Window > 0 and incidents.CountedReports >= 1 and incidents.SustainWindows >= 1) then
		fail("Incidents needs Window > 0, CountedReports >= 1 and SustainWindows >= 1")
	end
	local lag = policy.Lag
	if not (lag.DiscountFullMs > lag.DiscountStartMs and lag.MinFactor >= 0 and lag.MinFactor <= 1 and lag.JoinGrace >= 0) then
		fail("Lag needs DiscountFullMs > DiscountStartMs, MinFactor in [0, 1] and JoinGrace >= 0")
	end
	local previousEnter = 0
	for index, level in policy.Levels do
		if not (level.Enter > previousEnter) then
			fail("Levels must have strictly ascending Enter scores (> 0), see Levels[" .. index .. "]")
		end
		if not (level.Exit >= 0 and level.Exit < level.Enter) then
			fail("Levels[" .. index .. "].Exit must be in [0, Enter)")
		end
		previousEnter = level.Enter
	end
end

local Methods = {}
Methods.__index = Methods

function Methods.NewEntry(self: ModelState, now: number): Entry
	return {
		Score = 0,
		Hard = 0,
		Updated = now,
		Joined = now,
		Level = 0,
		LevelSince = now,
		Peak = 0,
		PeakLevel = 0,
		Total = 0,
		Counts = {},
		Incidents = {},
		HardBy = {}, -- (audit 2026-11-12, D4)
	}
end

-- Forgets everything but the join time (specs, admin tools).
function Methods.Reset(self: ModelState, entry: Entry, now: number)
	entry.Score = 0
	entry.Hard = 0
	entry.Updated = now
	entry.Level = 0
	entry.LevelSince = now
	entry.Peak = 0
	entry.PeakLevel = 0
	entry.Total = 0
	table.clear(entry.Counts)
	table.clear(entry.Incidents)
	entry.HardBy = {} -- (audit 2026-11-12, D4)
end

function Methods.Classify(self: ModelState, category: string): ClassName
	local cached = self._classes[category]
	if cached ~= nil then
		return cached :: ClassName
	end
	local policy = self.Policy
	local className: ClassName = policy.Categories[category] or policy.DefaultClass
	if policy.Categories[category] == nil then
		for _, rule in policy.Prefixes do
			if string.sub(category, 1, #rule.Prefix) == rule.Prefix then
				className = rule.Class
				break
			end
		end
	end
	if self._cachedClasses < MAX_CACHED_CLASSES then
		self._classes[category] = className
		self._cachedClasses += 1
	end
	return className
end

-- Multiplier for lag-sensitive weights at a round-trip ping (ms); 1 when the ping is unknown.
function Methods.LagFactor(self: ModelState, pingMs: number?): number
	local lag = self.Policy.Lag
	if pingMs == nil or pingMs ~= pingMs or pingMs <= lag.DiscountStartMs then
		return 1
	end
	if pingMs >= lag.DiscountFullMs then
		return lag.MinFactor
	end
	local t = (pingMs - lag.DiscountStartMs) / (lag.DiscountFullMs - lag.DiscountStartMs)
	return 1 - t * (1 - lag.MinFactor)
end

function Methods.Decay(self: ModelState, entry: Entry, now: number)
	local elapsed = now - entry.Updated
	if elapsed <= 0 then
		return -- same instant, or a clock that went backwards: keep the score as is
	end
	local factor = 0.5 ^ (elapsed / self.Policy.HalfLife)
	entry.Score *= factor
	entry.Hard *= factor
	if entry.Score < EPSILON then
		entry.Score = 0
	end
	if entry.Hard < EPSILON then
		entry.Hard = 0
	end
	-- (audit 2026-11-12, D4) each category's evidence decays with the total
	local byCategory = entry.HardBy
	if byCategory ~= nil then
		for category, value in byCategory do
			local decayed = value * factor
			byCategory[category] = if decayed < EPSILON then nil else decayed
		end
	end
	entry.Updated = now
end

-- (audit 2026-11-12, D4 / server_meta#7) Whether `entry` has the kinds of evidence `level` asks for: MinHardCategories
-- categories with at least HardCategoryMin of decayed evidence each, or one CertainCategories category with that much.
local function enoughKinds(policy: Policy, entry: Entry, level: any): boolean
	local needed = level.MinHardCategories
	if type(needed) ~= "number" or needed <= 1 then
		return true
	end
	local floor = (policy :: any).HardCategoryMin or 10
	local certain: { string } = (policy :: any).CertainCategories or {}
	local kinds = 0
	for category, value in entry.HardBy or {} do
		if value >= floor then
			if table.find(certain, category) ~= nil then
				return true
			end
			kinds += 1
		end
	end
	return kinds >= needed
end

local function evaluate(policy: Policy, entry: Entry, now: number): number
	local levels = policy.Levels
	local current = entry.Level
	for index = #levels, current + 1, -1 do
		local level = levels[index]
		if entry.Score >= level.Enter and entry.Hard >= (level.MinHard or 0) and enoughKinds(policy, entry, level) then
			entry.Level = index
			entry.LevelSince = now
			if index > entry.PeakLevel then
				entry.PeakLevel = index
			end
			return index
		end
	end
	if current == 0 then
		return 0
	end
	local held = levels[current]
	if entry.Score >= held.Exit or now - entry.LevelSince < (held.MinDuration or 0) then
		return current
	end
	local down = 0
	for index = current - 1, 1, -1 do
		if entry.Score >= levels[index].Exit then
			down = index
			break
		end
	end
	entry.Level = down
	entry.LevelSince = now
	return down
end

--[[
	Records one report. Returns (score added, level after, level before). Never raises for an unknown
	severity (weighs as Medium) or category (DefaultClass).
]]
function Methods.Record(self: ModelState, entry: Entry, category: string, severity: string, now: number, pingMs: number?): (number, number, number)
	local policy = self.Policy
	local previous = entry.Level
	Methods.Decay(self, entry, now)
	entry.Total += 1
	entry.Counts[category] = (entry.Counts[category] or 0) + 1

	-- Burst collapse and flood detection, per category.
	local rules = policy.Incidents
	local incident = entry.Incidents[category]
	if incident == nil then
		incident = { Start = now, Count = 0, Streak = 0, Contribution = 0, ContributionAt = now }
		entry.Incidents[category] = incident
	elseif now - incident.Start >= rules.Window then
		local backToBack = now - incident.Start < 2 * rules.Window
		incident.Streak = if backToBack and incident.Count >= rules.CountedReports then incident.Streak + 1 else 0
		incident.Start = now
		incident.Count = 0
	end
	incident.Count += 1

	local added = 0
	local hard = false
	if incident.Count <= rules.CountedReports then
		local weight = policy.SeverityWeights[severity]
		if weight == nil then
			weight = policy.SeverityWeights.Medium or 0
		end
		local class = policy.Classes[Methods.Classify(self, category)]
		-- (2026-10-12, live fix) a lag artefact stays what it is however long it lasts: a server state behind
		-- the client's trips the same check in every window, exactly like a hack would
		if class.Promotable and incident.Streak >= rules.SustainWindows and not self._lagArtefacts[category] then
			class = policy.Classes.Integrity -- sustained all the time: not latency
		end
		added = weight * class.Multiplier
		hard = class.Hard
		if class.LagSensitive then
			if now - entry.Joined < policy.Lag.JoinGrace then
				added = 0
			else
				added *= Methods.LagFactor(self, pingMs)
			end
		end
		local cap = class.Cap
		local capped = cap ~= nil and added > 0
		local contribution = 0
		if cap ~= nil and added > 0 then
			contribution = incident.Contribution
			local elapsed = now - incident.ContributionAt
			if elapsed > 0 then
				contribution *= 0.5 ^ (elapsed / policy.HalfLife)
			end
			added = math.max(0, math.min(added, cap - contribution))
		end
		-- (2026-10-12, live fix) the non-evidence part of the score (decayed above, like Score and Hard) never
		-- passes NonEvidenceCap, whatever the number of categories adding to it
		local nonEvidenceCap = policy.NonEvidenceCap
		if nonEvidenceCap ~= nil and not hard and added > 0 then
			local soft = math.max(0, entry.Score - entry.Hard)
			added = math.max(0, math.min(added, nonEvidenceCap - soft))
		end
		if capped then
			incident.Contribution = contribution + added
			incident.ContributionAt = math.max(now, incident.ContributionAt)
		end
	end

	if added > 0 then
		entry.Score += added
		if hard then
			entry.Hard += added
			local byCategory = entry.HardBy -- (audit 2026-11-12, D4)
			if byCategory == nil then
				byCategory = {}
				entry.HardBy = byCategory
			end
			byCategory[category] = (byCategory[category] or 0) + added
		end
		if entry.Score > entry.Peak then
			entry.Peak = entry.Score
		end
	end
	return added, evaluate(policy, entry, now), previous
end

-- Decays the entry to `now` and re-evaluates its level. Returns (level after, level before).
function Methods.Refresh(self: ModelState, entry: Entry, now: number): (number, number)
	local previous = entry.Level
	Methods.Decay(self, entry, now)
	return evaluate(self.Policy, entry, now), previous
end

function Methods.LevelName(self: ModelState, level: number): string
	if level == 0 then
		return "Clean"
	end
	local info = self.Policy.Levels[level]
	return if info then info.Name else "Clean"
end

function Methods.LevelIndex(self: ModelState, name: string): number?
	if name == "Clean" then
		return 0
	end
	for index, level in self.Policy.Levels do
		if level.Name == name then
			return index
		end
	end
	return nil
end

-- A plain copy for logs, telemetry and specs (top categories by count, default 5).
function Methods.Snapshot(self: ModelState, entry: Entry, now: number, top: number?): Snapshot
	Methods.Decay(self, entry, now)
	local list: { CategoryCount } = {}
	for category, count in entry.Counts do
		table.insert(list, { Category = category, Count = count })
	end
	table.sort(list, function(a, b)
		if a.Count ~= b.Count then
			return a.Count > b.Count
		end
		return a.Category < b.Category
	end)
	local limit = top or 5
	while #list > limit do
		table.remove(list)
	end
	return {
		Score = entry.Score,
		Hard = entry.Hard,
		Level = entry.Level,
		LevelName = Methods.LevelName(self, entry.Level),
		Peak = entry.Peak,
		PeakLevel = Methods.LevelName(self, entry.PeakLevel),
		Total = entry.Total,
		Top = list,
	}
end

function SuspicionModel.new(policy: Policy?): Model
	local resolved = policy or SecurityConfig
	SuspicionModel.validatePolicy(resolved)
	local lagArtefacts: { [string]: boolean } = {}
	for _, category in resolved.LagArtefacts or {} do
		lagArtefacts[category] = true
	end
	local state: ModelState = {
		Policy = resolved,
		_classes = {},
		_cachedClasses = 0,
		_lagArtefacts = lagArtefacts,
	}
	return (setmetatable(state, Methods) :: any) :: Model
end

return SuspicionModel
