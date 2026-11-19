--!strict
-- Loading/LoadingProgress (2026-10-10, reference/loading_screen/PLAN.md §4, §8, §9): what the loading screen's bar
-- waits for (ReplicatedFirst.LoadingScreen.Progress: weights, timeouts, the status line, never backwards), then a
-- Manual screen on a detached clone of the template driven by StepAt: the intro, the minimum time, the outro only
-- once loading is done, Revealing / Done and the clean-up, the 45 s cap, a failed boot, a slow save, Studio's
-- "Short" mode, the tips' turns and Abort.

local ReplicatedFirst = game:GetService("ReplicatedFirst")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local module = ReplicatedFirst:FindFirstChild("LoadingScreen")
local template = ReplicatedFirst:FindFirstChild("LoadingGui")

local STEP = 1 / 30

return function(t: TestKit.Context)
	if module == nil or not module:IsA("ModuleScript") or template == nil or not template:IsA("ScreenGui") then
		t.skip("no ReplicatedFirst.LoadingScreen / LoadingGui in this place", function() end)
		return
	end
	local LoadingScreen = require(module) :: any
	local Progress = LoadingScreen.Progress
	local Times = LoadingScreen.Times

	-- a Manual screen on a detached folder; `hooks` = the Join / Boot readers (default: neither ever arrives)
	local function newScreen(options: { [string]: any }?): (any, Folder)
		local holder = Instance.new("Folder")
		local o: { [string]: any } = {
			Template = template,
			Parent = holder,
			Manual = true,
			Mode = "Full",
			Reduced = false,
			Low = false,
			Watch = true,
			Loaded = function(): boolean
				return false
			end,
			BootState = function(): string?
				return "Booting"
			end,
		}
		for key, value in options or {} do
			o[key] = value
		end
		return LoadingScreen.new(o), holder
	end

	local function run(screen: any, from: number, to: number, each: ((at: number) -> ())?)
		local at = from
		while at <= to + 1e-9 do
			screen:StepAt(at)
			if each ~= nil then
				each(at)
			end
			at += STEP
		end
	end

	local function finishAll(screen: any)
		for _, spec in LoadingScreen.Stages do
			screen:Finish(spec.Name)
		end
	end

	t.describe("the stages (pure)", function()
		t.it("has five stages whose weights add up to 1, in the plan's order", function()
			local names, total = {}, 0
			for _, spec in LoadingScreen.Stages do
				table.insert(names, spec.Name)
				total += spec.Weight
			end
			t.expect(names).toEqual({ "Join", "Boot", "Save", "Lobby", "Pictures" })
			t.expect(total).toBeCloseTo(1, 1e-9)
		end)

		t.it("adds the finished weights and the running fractions; a report never goes back", function()
			local state = Progress.new()
			t.expect(Progress.target(state)).toBe(0)
			Progress.finish(state, "Join", 0)
			t.expect(Progress.target(state)).toBeCloseTo(0.25, 1e-9)
			Progress.report(state, "Save", 0.5)
			t.expect(Progress.target(state)).toBeCloseTo(0.25 + 0.125, 1e-9)
			Progress.report(state, "Save", 0.2)
			t.expect(Progress.target(state)).toBeCloseTo(0.375, 1e-9)
			Progress.report(state, "Nope", 1)
			Progress.report(state, "Save", 0 / 0)
			t.expect(Progress.target(state)).toBeCloseTo(0.375, 1e-9)
			for _, spec in LoadingScreen.Stages do
				Progress.finish(state, spec.Name, 1)
			end
			t.expect(Progress.target(state)).toBe(1)
			t.expect(Progress.complete(state)).toBe(true)
		end)

		t.it("runs a stage's timeout from when the stages before it are done, and creeps the running one", function()
			local state = Progress.new()
			Progress.step(state, 0)
			t.expect(state.Stages.Join.ActiveAt).toBe(0)
			t.expect(state.Stages.Boot.ActiveAt).toBeNil()
			Progress.step(state, 8)
			t.expect(state.Stages.Join.Fraction).toBeGreaterThan(0.25)
			t.expect(state.Stages.Join.Fraction).toBeLessThan(0.36)
			Progress.finish(state, "Join", 10)
			Progress.step(state, 10)
			t.expect(state.Stages.Boot.ActiveAt).toBe(10)
			t.expect(Progress.step(state, 39.9)).toEqual({})
			t.expect(Progress.step(state, 40)).toEqual({ "Boot" })
			t.expect(state.Stages.Boot.TimedOut).toBe(true)
			t.expect(state.Stages.Save.ActiveAt).toBe(40)
		end)

		t.it("shows the first stage not done, and a slow save's note for a moment", function()
			local state = Progress.new()
			t.expect(Progress.status(state, 0)).toBe("Joining the server...")
			Progress.finish(state, "Join", 0)
			Progress.finish(state, "Boot", 0)
			t.expect(Progress.status(state, 0)).toBe("Fetching your save...")
			Progress.step(state, 0)
			t.expect(Progress.step(state, 20)).toEqual({ "Save" })
			t.expect(Progress.status(state, 20.5)).toBe("Your save is taking a while...")
			t.expect(Progress.status(state, 23)).toBe("Loading the lobby...")
			Progress.finish(state, "Lobby", 23)
			t.expect(Progress.status(state, 23)).toBe("Loading...")
		end)
	end)

	t.describe("a screen (Manual, StepAt)", function()
		t.it("plays the intro at once (Manual: no picture wait) and then idles", function()
			local screen, holder = newScreen()
			screen:StepAt(0)
			t.expect(screen:Inspect().Phase).toBe("Intro")
			t.expect(screen.Gui.Parent).toBe(holder)
			t.expect(screen.Gui.Enabled).toBe(true)
			run(screen, STEP, 1.05)
			t.expect(screen:Inspect().Phase).toBe("Idle")
			t.expect(screen:IsHolding()).toBe(true)
			screen:Destroy()
			holder:Destroy()
		end)

		t.it("never starts the outro before 2.5 s, and the bar never goes backwards", function()
			local screen, holder = newScreen()
			local last = -1
			local outroAt: number? = nil
			run(screen, 0, 4, function(at: number)
				if at >= 0.1 and at < 0.1 + STEP then
					finishAll(screen)
				end
				local info = screen:Inspect()
				t.expect(info.Fill).toBeGreaterThanOrEqual(last)
				last = info.Fill
				if info.Phase == "Outro" and outroAt == nil then
					outroAt = at
				end
			end)
			t.expect(outroAt).never.toBeNil()
			t.expect(outroAt :: number).toBeGreaterThanOrEqual(Times.MinShown)
			t.expect(outroAt :: number).toBeLessThan(Times.MinShown + 1.2)
			t.expect(last).toBeGreaterThan(0.99)
			screen:Destroy()
			holder:Destroy()
		end)

		t.it("starts the bar empty when it comes in and fills it from 0, even when loading is already done", function()
			local screen, holder = newScreen()
			finishAll(screen)
			local barIn = Times.TextsIn + 2 * Times.TextGap + Times.TextFade
			local samples: { [string]: number } = {}
			local last = -1
			local outroAt: number? = nil
			run(screen, 0, 4, function(at: number)
				local info = screen:Inspect()
				t.expect(info.Target).toBe(1) -- everything was done before the first frame
				t.expect(info.Fill).toBeGreaterThanOrEqual(last)
				last = info.Fill
				if at <= barIn - STEP then
					t.expect(info.Fill).toBe(0) -- nothing before the bar has faded in
				end
				if samples.Half == nil and at >= barIn + 0.6 then
					samples.Half = info.Fill
				end
				if outroAt == nil and info.Phase == "Outro" then
					outroAt = at
					samples.AtOutro = info.Fill
				end
			end)
			t.expect(samples.Half).never.toBeNil()
			t.expect(samples.Half :: number).toBeGreaterThan(0.1)
			t.expect(samples.Half :: number).toBeLessThan(0.5) -- it runs up, it doesn't jump
			t.expect(outroAt).never.toBeNil()
			t.expect(outroAt :: number).toBeGreaterThanOrEqual(barIn + 1 / Times.FillRate) -- the full run first
			t.expect(samples.AtOutro :: number).toBeGreaterThan(0.99)
			screen:Destroy()
			holder:Destroy()
		end)

		t.it("waits for every stage: no outro while one is missing (until its timeout)", function()
			local screen, holder = newScreen({
				Loaded = function(): boolean
					return true
				end,
				BootState = function(): string?
					return "Ready"
				end,
			})
			run(screen, 0, 4)
			screen:Finish("Save")
			screen:Finish("Lobby")
			run(screen, 4 + STEP, 8)
			local info = screen:Inspect()
			t.expect(info.Phase).toBe("Idle")
			t.expect(info.Stages.Join.Done).toBe(true)
			t.expect(info.Stages.Boot.Done).toBe(true)
			t.expect(info.Stages.Pictures.Done).toBe(false)
			t.expect(info.Status).toBe("Loading...")
			t.expect(info.Target).toBeLessThan(1)
			screen:Finish("Pictures")
			run(screen, 8 + STEP, 9)
			t.expect(screen:Inspect().Phase).toBe("Outro")
			screen:Destroy()
			holder:Destroy()
		end)

		t.it("fires Revealing 2.35 s into the outro and Done at 3.35 s, then destroys the screen", function()
			local screen, holder = newScreen()
			local fired: { string } = {}
			screen.Revealing:Connect(function()
				table.insert(fired, "Revealing")
			end)
			screen.Done:Connect(function()
				table.insert(fired, "Done")
			end)
			local outroAt, revealedAt, doneAt = nil :: number?, nil :: number?, nil :: number?
			run(screen, 0, 7, function(at: number)
				if at < STEP then
					finishAll(screen)
				end
				if screen:IsDone() then
					doneAt = doneAt or at
					return
				end
				local info = screen:Inspect()
				if outroAt == nil and info.Phase == "Outro" then
					outroAt = at
				end
				if revealedAt == nil and info.Revealed then
					revealedAt = at
				end
				t.expect(screen:IsHolding()).toBe(not info.Revealed)
			end)
			task.wait() -- BindableEvent handlers run deferred here
			t.expect(fired).toEqual({ "Revealing", "Done" })
			t.expect(outroAt).never.toBeNil()
			t.expect(revealedAt).never.toBeNil()
			t.expect(doneAt).never.toBeNil()
			t.expect((revealedAt :: number) - (outroAt :: number)).toBeCloseTo(Times.Reveal, 2 * STEP)
			t.expect((doneAt :: number) - (outroAt :: number)).toBeCloseTo(Times.End, 2 * STEP)
			t.expect(screen:IsHolding()).toBe(false)
			t.expect(screen.Gui.Parent).toBeNil()
			holder:Destroy()
		end)

		t.it("leaves after 45 s whatever happens, reading 'Almost there...'", function()
			local screen, holder = newScreen()
			local at = 0
			while at < 44.9 do
				screen:StepAt(at)
				at += 0.5
			end
			t.expect(screen:Inspect().Phase).toBe("Idle")
			screen:StepAt(45)
			local info = screen:Inspect()
			t.expect(info.Phase).toBe("Outro")
			t.expect(info.Capped).toBe(true)
			t.expect(info.Status).toBe("Almost there...")
			screen:Destroy()
			holder:Destroy()
		end)

		t.it("shows the error line on a failed boot and leaves after 5 s", function()
			local screen, holder = newScreen({
				Loaded = function(): boolean
					return true
				end,
				BootState = function(): string?
					return "Failed"
				end,
			})
			run(screen, 0, 4.9)
			local info = screen:Inspect()
			t.expect(info.Failed).toBe(true)
			t.expect(info.Phase).toBe("Idle")
			t.expect(info.Status).toBe("Something went wrong. Rejoin if the game doesn't start.")
			run(screen, 4.9 + STEP, 5.1)
			t.expect(screen:Inspect().Phase).toBe("Outro")
			screen:Destroy()
			holder:Destroy()
		end)

		t.it("moves on from a slow save after 20 s with a note", function()
			local screen, holder = newScreen({
				Loaded = function(): boolean
					return true
				end,
				BootState = function(): string?
					return "Ready"
				end,
			})
			local at = 0
			while at < 20.4 do
				screen:StepAt(at)
				at += 0.1
			end
			local info = screen:Inspect()
			t.expect(info.Stages.Save.TimedOut).toBe(true)
			t.expect(info.Status).toBe("Your save is taking a while...")
			screen:Destroy()
			holder:Destroy()
		end)

		t.it("Studio's Short mode has no minimum time (only the bar's own run) and a 1.4 s outro", function()
			local screen, holder = newScreen({ Mode = "Short" })
			local outroAt: number? = nil
			local doneAt: number? = nil
			run(screen, 0, 5, function(at: number)
				if at < STEP then
					finishAll(screen)
				end
				local phase = screen:Inspect().Phase
				if outroAt == nil and phase == "Outro" then
					outroAt = at
				end
				if doneAt == nil and screen:IsDone() then
					doneAt = at
				end
			end)
			t.expect(outroAt).never.toBeNil()
			t.expect(outroAt :: number).toBeLessThan(3.2) -- once the bar has run from empty (about 2.6 s)
			t.expect(doneAt).never.toBeNil()
			t.expect((doneAt :: number) - (outroAt :: number)).toBeLessThanOrEqual(1.5)
			screen:Destroy()
			holder:Destroy()
		end)

		t.it("finishes every stage itself with Fake (the DevBridge Replay)", function()
			local screen, holder = newScreen({ Fake = 1 })
			run(screen, 0, 0.9)
			t.expect(screen:Inspect().Stages.Save.Done).toBe(false)
			run(screen, 0.9 + STEP, 1.1)
			t.expect(screen:Inspect().Stages.Save.Done).toBe(true)
			t.expect(screen:Inspect().Stages.Join.Done).toBe(true)
			screen:Destroy()
			holder:Destroy()
		end)

		t.it("shows the device's tips, one every 4.5 s", function()
			local screen, holder = newScreen()
			screen:SetTips({ "Tip A", "Tip B" })
			local first = screen:Inspect().Tip
			t.expect(first == "Tip A" or first == "Tip B").toBe(true)
			run(screen, 0, 4.6)
			t.expect(screen:Inspect().Tip).toBe(first)
			run(screen, 4.6 + STEP, 4.9)
			t.expect(screen:Inspect().Tip).never.toBe(first)
			screen:Destroy()
			holder:Destroy()
		end)

		t.it("Abort takes the screen down and fires Revealing and Done (never trapped)", function()
			local screen, holder = newScreen()
			local fired: { string } = {}
			screen.Revealing:Connect(function()
				table.insert(fired, "Revealing")
			end)
			screen.Done:Connect(function()
				table.insert(fired, "Done")
			end)
			screen:StepAt(0)
			screen:Abort("spec")
			task.wait()
			t.expect(fired).toEqual({ "Revealing", "Done" })
			t.expect(screen:IsDone()).toBe(true)
			t.expect(screen.Gui.Parent).toBeNil()
			holder:Destroy()
		end)
	end)
end
