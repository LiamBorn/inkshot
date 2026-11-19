--!strict
-- Budgeted job scheduling: FIFO per face lane, nearest/visible lanes first, resumable jobs, progress guarantee.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local Scheduler = require(StarterPlayer.StarterPlayerScripts.Client.Rendering.PaintRenderer.PaintRenderScheduler)

local function job(log: { string }, name: string, slices: number?): Scheduler.Job
	local remaining = slices or 1
	return {
		Created = 0,
		Run = function(_, _deadline: number): boolean
			table.insert(log, name)
			remaining -= 1
			return remaining <= 0
		end,
	}
end

return function(t: TestKit.Context)
	t.it("keeps each lane first-in first-out", function()
		local scheduler = Scheduler.new()
		local log = {}
		scheduler:Enqueue(1, job(log, "a1"))
		scheduler:Enqueue(1, job(log, "a2"))
		scheduler:Enqueue(1, job(log, "a3"))
		scheduler:Step(os.clock() + 1, 0, nil)
		t.expect(log).toEqual({ "a1", "a2", "a3" })
		t.expect(scheduler:Pending()).toBe(0)
	end)

	t.it("serves the nearest visible lane first", function()
		local scheduler = Scheduler.new()
		local log = {}
		scheduler:SetLaneFocus(1, Vector3.new(0, 0, -200), 4) -- far, in front
		scheduler:SetLaneFocus(2, Vector3.new(0, 0, -20), 4) -- near, in front
		scheduler:SetLaneFocus(3, Vector3.new(0, 0, 30), 4) -- near, behind the camera
		scheduler:Enqueue(1, job(log, "far"))
		scheduler:Enqueue(3, job(log, "behind"))
		scheduler:Enqueue(2, job(log, "near"))
		local view = { Position = Vector3.zero, Look = Vector3.new(0, 0, -1), CosLimit = math.cos(math.rad(50)) }
		scheduler:Step(os.clock() + 1, 0, view)
		t.expect(log[1]).toBe("near")
		t.expect(log[2]).toBe("behind") -- 26 studs x off-screen penalty 4 still beats 196 studs
		t.expect(log[3]).toBe("far")
	end)

	t.it("lets old work overtake near work eventually (no starvation)", function()
		local scheduler = Scheduler.new()
		local log = {}
		scheduler:SetLaneFocus(1, Vector3.new(0, 0, -300), 1)
		scheduler:SetLaneFocus(2, Vector3.new(0, 0, -10), 1)
		local old = job(log, "old")
		old.Created = 0
		local fresh = job(log, "fresh")
		fresh.Created = 100
		scheduler:Enqueue(1, old)
		scheduler:Enqueue(2, fresh)
		local view = { Position = Vector3.zero, Look = Vector3.new(0, 0, -1), CosLimit = 0.5 }
		scheduler:Step(os.clock() + 1, 100, view)
		t.expect(log[1]).toBe("old")
	end)

	t.it("resumes an unfinished job next step and always makes progress past the deadline", function()
		local scheduler = Scheduler.new()
		local log = {}
		scheduler:Enqueue(1, job(log, "big", 3))
		scheduler:Enqueue(1, job(log, "after"))
		local past = os.clock() - 1
		scheduler:Step(past, 0, nil)
		t.expect(log).toEqual({ "big" })
		scheduler:Step(past, 0, nil)
		scheduler:Step(past, 0, nil)
		t.expect(log).toEqual({ "big", "big", "big" })
		scheduler:Step(past, 0, nil)
		t.expect(log).toEqual({ "big", "big", "big", "after" })
		t.expect(scheduler:Pending()).toBe(0)
	end)

	t.it("cancels everything on Clear", function()
		local scheduler = Scheduler.new()
		local cancelled = 0
		for _ = 1, 3 do
			scheduler:Enqueue(7, {
				Created = 0,
				Run = function(_, _deadline: number): boolean
					return true
				end,
				Cancel = function()
					cancelled += 1
				end,
			})
		end
		scheduler:Clear()
		t.expect(cancelled).toBe(3)
		t.expect(scheduler:Pending()).toBe(0)
	end)

	-- (Chat 37) per-job priority: urgent ink (the local player's, ink in view) does not wait behind a face's backlog
	local function rectJob(log: { string }, name: string, x0: number, x1: number, urgent: boolean?): Scheduler.Job
		local j = job(log, name)
		j.Rect = { Page = 1, X0 = x0, Y0 = 0, X1 = x1, Y1 = 10 }
		j.Urgent = urgent
		return j
	end

	t.it("lets an urgent job overtake older jobs of its lane that it does not overlap", function()
		local scheduler = Scheduler.new()
		local log = {}
		for index = 1, 5 do
			scheduler:Enqueue(1, rectJob(log, "old" .. index, index * 10, index * 10 + 8))
		end
		scheduler:Enqueue(1, rectJob(log, "urgent", 200, 210, true))
		-- one job only this step: the urgent one goes first
		scheduler:Step(os.clock() - 1, 0, nil)
		t.expect(log).toEqual({ "urgent" })
		t.expect(scheduler.Promoted).toBe(1)
		scheduler:Step(os.clock() + 1, 0, nil)
		t.expect(log).toEqual({ "urgent", "old1", "old2", "old3", "old4", "old5" })
		t.expect(scheduler:Pending()).toBe(0)
	end)

	t.it("never lets a job overtake an older job it overlaps, nor one without a rect", function()
		local scheduler = Scheduler.new()
		local log = {}
		scheduler:Enqueue(1, rectJob(log, "under", 0, 20))
		scheduler:Enqueue(1, rectJob(log, "over", 10, 30, true)) -- overlaps "under": newest ink must land on top
		scheduler:Step(os.clock() + 1, 0, nil)
		t.expect(log).toEqual({ "under", "over" })
		local barrier = Scheduler.new()
		local log2 = {}
		barrier:Enqueue(1, job(log2, "rebuild")) -- no rect: a whole-face rebuild
		barrier:Enqueue(1, rectJob(log2, "urgent", 500, 510, true))
		barrier:Step(os.clock() + 1, 0, nil)
		t.expect(log2).toEqual({ "rebuild", "urgent" })
		t.expect(barrier.Promoted).toBe(0)
	end)

	t.it("runs Overtake jobs (the local player's predicted ink) before any lane job, overlapping or not", function()
		local scheduler = Scheduler.new()
		local log = {}
		for index = 1, 300 do -- a backlog longer than the promotion scan
			scheduler:Enqueue(1, rectJob(log, "old" .. index, 0, 50))
		end
		local predicted = rectJob(log, "predicted", 10, 20, true)
		predicted.Overtake = true
		scheduler:Enqueue(1, predicted)
		scheduler:Step(os.clock() - 1, 0, nil) -- one job only
		t.expect(log).toEqual({ "predicted" })
		t.expect(scheduler:Pending()).toBe(300)
		scheduler:Clear()
		t.expect(scheduler:Pending()).toBe(0)
	end)

	t.it("ranks jobs by their own focus, not only their face's", function()
		local scheduler = Scheduler.new()
		local log = {}
		-- lane 1: a huge floor centred far away, but its job lands right in front of the camera
		scheduler:SetLaneFocus(1, Vector3.new(0, 0, -300), 10)
		scheduler:SetLaneFocus(2, Vector3.new(0, 0, -60), 4)
		local near = job(log, "near spot of the far floor")
		near.Focus = Vector3.new(0, 0, -8)
		near.Radius = 2
		scheduler:Enqueue(2, job(log, "middle"))
		scheduler:Enqueue(1, near)
		local view = { Position = Vector3.zero, Look = Vector3.new(0, 0, -1), CosLimit = math.cos(math.rad(50)) }
		scheduler:Step(os.clock() + 1, 0, view)
		t.expect(log[1]).toBe("near spot of the far floor")
		t.expect(log[2]).toBe("middle")
	end)

	t.it("stays dense after many finished jobs (no holes in the lane)", function()
		local scheduler = Scheduler.new()
		local log = {}
		for index = 1, 200 do
			scheduler:Enqueue(1, job(log, tostring(index)))
		end
		scheduler:Step(os.clock() + 5, 0, nil)
		t.expect(#log).toBe(200)
		t.expect(log[200]).toBe("200")
		scheduler:Enqueue(1, job(log, "later"))
		scheduler:Step(os.clock() + 1, 0, nil)
		t.expect(log[201]).toBe("later")
	end)
end
