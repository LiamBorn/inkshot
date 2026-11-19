--!strict
--[[
	PaintRenderScheduler — runs queued paint jobs under a per-frame time budget, most important first.

	Jobs live in LANES (one per painted face). A lane is first-in first-out, which keeps splats on a face composited
	in record order (newest ink on top). Between lanes, the one whose next job is nearest to the camera and on screen
	goes first; waiting jobs gain priority with age so nothing starves. A job may be resumable: Run returns false
	when it stopped at the deadline and is resumed next frame.

	(Chat 37) Priority per JOB, not per face: a job may carry its own Focus / Radius (a splat's position on a big
	floor, instead of the floor's centre), an Urgent flag (ink in view near the camera: its score is divided by
	UrgentFactor) and a texel Rect. An urgent job may run before older jobs of its lane when its Rect overlaps none
	of them (so the order still holds wherever two splats overlap): ink in view no longer waits behind a whole floor's
	backlog. A job without a Rect is never overtaken. Each lane keeps its urgent jobs in a list and each urgent job
	remembers the older job that blocks it (rechecked only once that one finished), so promotion stays cheap with
	thousands of queued jobs. An Overtake job (the local player's predicted ink) runs before every lane job; the
	older splats it jumps are corrected by its confirmed record.
	Lanes are scored once per frame and re-scored only after one of their jobs ran.

	Gameplay never waits for this: it only draws.
	Owner: Chat 05 (private helper of PaintRenderer); per-job priority and promotion: Chat 37.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PaintVisualConfig = require(ReplicatedStorage.Shared.Config.PaintVisualConfig)

local PRIORITY = PaintVisualConfig.Priority

export type Rect = {
	Page: number,
	X0: number, -- texel rect [X0, X1) x [Y0, Y1) on that page
	Y0: number,
	X1: number,
	Y1: number,
}

export type Job = {
	Run: (self: Job, deadline: number) -> boolean, -- true = finished
	Cancel: ((self: Job) -> ())?,
	Created: number, -- os.clock() when queued
	-- (Chat 37, optional) the job's own priority inputs
	Focus: Vector3?, -- world position (default: the lane's focus)
	Radius: number?, -- bounding radius around Focus (default: the lane's radius)
	Urgent: boolean?, -- score / UrgentFactor; may overtake older non-overlapping jobs of its lane
	Rect: Rect?, -- texels it writes (nil: a barrier nothing overtakes)
	-- runs before every lane job, overlapping or not (the local player's predicted ink: an older splat drawn
	-- over it afterwards is corrected when its confirmed record lands on top)
	Overtake: boolean?,
}

export type View = {
	Position: Vector3,
	Look: Vector3,
	CosLimit: number,
}

-- Scheduler bookkeeping kept on each queued job (private).
type Slot = {
	Index: number, -- logical index in its lane (physical = Index - lane.Shift)
	Finished: boolean,
	Blocker: Job?, -- an older pending job of the lane that overlaps it (overtaking waits until it finished)
	ScanFrom: number, -- logical index: older jobs before it were checked and do not overlap
}

type Lane = {
	Key: number,
	Jobs: { Job },
	Head: number,
	Shift: number, -- logical index of physical slot 0 (grows when the front is compacted)
	Focus: Vector3,
	Radius: number,
	Active: boolean, -- listed in the scheduler's active lanes
	Urgents: { Job }, -- urgent jobs still pending, oldest first
	Score: number, -- cached this frame
	Pick: Job?, -- the job the score belongs to
}

export type Scheduler = {
	Enqueue: (self: Scheduler, laneKey: number, job: Job) -> (),
	SetLaneFocus: (self: Scheduler, laneKey: number, focus: Vector3, radius: number) -> (),
	Step: (self: Scheduler, deadline: number, now: number, view: View?) -> number,
	Pending: (self: Scheduler) -> number,
	Clear: (self: Scheduler) -> (),
	JobsRun: number,
	Promoted: number, -- urgent jobs run ahead of older jobs of their lane
	_lanes: { [number]: Lane },
	_active: { Lane },
	_front: { Job }, -- Overtake jobs: before every lane
	_slots: { [Job]: Slot },
	_pending: number,
}

local Scheduler = {}
Scheduler.__index = Scheduler

-- A slot whose job already ran out of order (promoted): skipped when the head reaches it.
local DONE: Job = table.freeze({
	Created = 0,
	Run = function(_: any, _deadline: number): boolean
		return true
	end,
}) :: any

local URGENT_FACTOR = PRIORITY.UrgentFactor or 20
local PROMOTE_CANDIDATES = 4 -- unblocked urgent jobs examined per lane and frame

function Scheduler.new(): Scheduler
	local self = setmetatable({
		JobsRun = 0,
		Promoted = 0,
		_lanes = {},
		_active = {},
		_front = {},
		_slots = setmetatable({}, { __mode = "k" }) :: any,
		_pending = 0,
	}, Scheduler)
	return (self :: any) :: Scheduler
end

local function getLane(self: Scheduler, key: number): Lane
	local lane = self._lanes[key]
	if lane == nil then
		lane = {
			Key = key,
			Jobs = {},
			Head = 1,
			Shift = 0,
			Focus = Vector3.zero,
			Radius = 0,
			Active = false,
			Urgents = {},
			Score = math.huge,
			Pick = nil,
		}
		self._lanes[key] = lane
	end
	return lane
end

function Scheduler.Enqueue(self: Scheduler, laneKey: number, job: Job)
	self._pending += 1
	if job.Overtake then
		-- runs before every lane job (first-in first-out among themselves)
		table.insert(self._front, job)
		return
	end
	local lane = getLane(self, laneKey)
	table.insert(lane.Jobs, job)
	local index = #lane.Jobs + lane.Shift
	self._slots[job] = { Index = index, Finished = false, Blocker = nil, ScanFrom = 0 }
	if job.Urgent then
		table.insert(lane.Urgents, job)
	end
	if not lane.Active then
		lane.Active = true
		table.insert(self._active, lane)
	end
end

-- The world position and bounding radius used to prioritise a lane (a face's centre and half-diagonal).
function Scheduler.SetLaneFocus(self: Scheduler, laneKey: number, focus: Vector3, radius: number)
	local lane = getLane(self, laneKey)
	lane.Focus = focus
	lane.Radius = radius
end

function Scheduler.Pending(self: Scheduler): number
	return self._pending
end

-- Visible-and-near first; age divides the score so old work eventually wins; urgent work goes first.
local function score(lane: Lane, job: Job, view: View?, now: number): number
	local age = now - job.Created
	local distance = 0
	local penalty = 1
	if view then
		local focus = job.Focus or lane.Focus
		local radius = job.Radius or lane.Radius
		local offset = focus - view.Position
		local length = offset.Magnitude
		distance = math.max(0, length - radius)
		if length > radius then
			local cosAngle = offset:Dot(view.Look) / length
			-- widen the cone by the job's angular radius
			local slack = math.min(1, radius / length)
			if cosAngle + slack < view.CosLimit then
				penalty = PRIORITY.OffscreenPenalty
			end
		end
	end
	local value = (distance + 1) * penalty / (1 + math.max(age, 0) * PRIORITY.AgeBoostPerSecond)
	if job.Urgent then
		value /= URGENT_FACTOR
	end
	return value
end

local function overlaps(a: Rect, b: Rect): boolean
	return a.Page == b.Page and a.X0 < b.X1 and b.X0 < a.X1 and a.Y0 < b.Y1 and b.Y0 < a.Y1
end

--[[
	The job may run before every older pending job of its lane: none of them writes into its rect. Incremental: the
	older jobs already found clear are not checked again, and a job blocked by an older one is not rechecked until
	that one finished.
]]
local function canOvertake(self: Scheduler, lane: Lane, job: Job): boolean
	local rect = job.Rect
	local slot = self._slots[job]
	if rect == nil or slot == nil then
		return false
	end
	local blocker = slot.Blocker
	if blocker ~= nil then
		local blockerSlot = self._slots[blocker]
		if blockerSlot ~= nil and not blockerSlot.Finished then
			return false
		end
		slot.Blocker = nil
	end
	local jobs = lane.Jobs
	local shift = lane.Shift
	local index = slot.Index - shift
	for k = math.max(lane.Head, slot.ScanFrom - shift), index - 1 do
		local older = jobs[k]
		if older ~= DONE then
			local other = older.Rect
			if other == nil or overlaps(other, rect) then
				slot.Blocker = older
				slot.ScanFrom = k + shift
				return false
			end
		end
	end
	slot.ScanFrom = index + shift
	return true
end

-- Skips finished (promoted) slots at the head; keeps the array dense.
local function settleHead(lane: Lane)
	local jobs = lane.Jobs
	while lane.Head <= #jobs and jobs[lane.Head] == DONE do
		lane.Head += 1
	end
	if lane.Head > #jobs then
		lane.Shift += #jobs
		table.clear(jobs)
		lane.Head = 1
	elseif lane.Head > 64 then
		-- drop finished jobs from the front (keeps the array dense; never leaves nil holes)
		local dropped = lane.Head - 1
		local remaining = #jobs - dropped
		table.move(jobs, lane.Head, #jobs, 1)
		for index = #jobs, remaining + 1, -1 do
			jobs[index] = nil
		end
		lane.Head = 1
		lane.Shift += dropped
	end
end

-- Scores a lane: its head job, or an unblocked urgent job further back that may overtake (cached in Score / Pick).
local function rescore(self: Scheduler, lane: Lane, view: View?, now: number)
	local jobs = lane.Jobs
	local head = lane.Head
	if head > #jobs then
		lane.Score = math.huge
		lane.Pick = nil
		return
	end
	local headJob = jobs[head]
	local best = score(lane, headJob, view, now)
	local pick = headJob
	local urgents = lane.Urgents
	if #urgents > 0 and not headJob.Urgent then
		local examined = 0
		local index = 1
		while index <= #urgents and examined < PROMOTE_CANDIDATES do
			local job = urgents[index]
			local slot = self._slots[job]
			if slot == nil or slot.Finished then
				table.remove(urgents, index) -- ran meanwhile (from the head)
				continue
			end
			index += 1
			if job == headJob then
				continue
			end
			local value = score(lane, job, view, now)
			if value < best and canOvertake(self, lane, job) then
				examined += 1
				best, pick = value, job
			elseif slot.Blocker == nil then
				examined += 1
			end
		end
	end
	lane.Score = best
	lane.Pick = pick
end

local function finish(self: Scheduler, lane: Lane, job: Job)
	local slot = self._slots[job]
	local jobs = lane.Jobs
	if slot ~= nil then
		slot.Finished = true
		local index = slot.Index - lane.Shift
		if index == lane.Head then
			lane.Head += 1
		else
			jobs[index] = DONE
			self.Promoted += 1
		end
		self._slots[job] = nil
	elseif jobs[lane.Head] == job then
		lane.Head += 1
	end
	if job.Urgent then
		local urgents = lane.Urgents
		local at = table.find(urgents, job)
		if at ~= nil then
			table.remove(urgents, at)
		end
	end
	self._pending -= 1
	self.JobsRun += 1
end

--[[
	Runs jobs until `deadline` (os.clock seconds). Returns the number of jobs finished this step.
]]
function Scheduler.Step(self: Scheduler, deadline: number, now: number, view: View?): number
	if self._pending == 0 then
		return 0
	end
	local finished = 0
	local ranAny = false
	-- Overtake jobs first (the local player's predicted ink): before every lane, under the same deadline rules
	local front = self._front
	while #front > 0 do
		if ranAny and os.clock() >= deadline then
			return finished
		end
		ranAny = true
		local job = front[1]
		if not job:Run(deadline) then
			return finished
		end
		table.remove(front, 1)
		self._pending -= 1
		self.JobsRun += 1
		finished += 1
	end
	if self._pending == 0 then
		return finished
	end
	local active = self._active
	-- drop drained lanes, score the others once for this frame
	for index = #active, 1, -1 do
		local lane = active[index]
		settleHead(lane)
		if lane.Head > #lane.Jobs then
			lane.Active = false
			table.clear(lane.Urgents)
			active[index] = active[#active]
			active[#active] = nil
		else
			rescore(self, lane, view, now)
		end
	end
	while true do
		-- progress guarantee: the most important job always gets one slice, even past the deadline
		if ranAny and os.clock() >= deadline then
			return finished
		end
		local best: Lane? = nil
		local bestScore = math.huge
		for _, lane in active do
			local value = lane.Score
			if value < bestScore or (value == bestScore and best ~= nil and lane.Key < best.Key) then
				best, bestScore = lane, value
			end
		end
		if best == nil or best.Pick == nil then
			return finished
		end
		local lane = best :: Lane
		local job = lane.Pick :: Job
		ranAny = true
		if not job:Run(deadline) then
			return finished
		end
		finish(self, lane, job)
		finished += 1
		settleHead(lane)
		rescore(self, lane, view, now)
		if self._pending == 0 then
			return finished
		end
	end
end

-- Cancels every queued job.
function Scheduler.Clear(self: Scheduler)
	for _, job in self._front do
		local cancel = job.Cancel
		if cancel then
			cancel(job)
		end
	end
	table.clear(self._front)
	for _, lane in self._lanes do
		for index = lane.Head, #lane.Jobs do
			local job = lane.Jobs[index]
			local cancel = job.Cancel
			if job ~= DONE and cancel then
				cancel(job)
			end
		end
		lane.Shift += #lane.Jobs
		table.clear(lane.Jobs)
		lane.Head = 1
		lane.Active = false
		table.clear(lane.Urgents)
		lane.Score = math.huge
		lane.Pick = nil
	end
	table.clear(self._active)
	table.clear(self._slots)
	self._pending = 0
end

return Scheduler
