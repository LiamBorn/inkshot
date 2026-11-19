local T = game.ServerStorage.Tests
local function findT(name) for _, d in T:GetDescendants() do if d.Name == name then return d end end end
local SE = game:GetService("ScriptEditorService")
local function editor(script)
	local src = script.Source
	local api = {}
	function api.rep(a, b)
		local i, j = src:find(a, 1, true)
		assert(i, "not found: " .. a:sub(1, 80))
		assert(not src:find(a, j + 1, true), "twice: " .. a:sub(1, 80))
		src = src:sub(1, i - 1) .. b .. src:sub(j + 1)
	end
	function api.done() SE:UpdateSourceAsync(script, function() return src end) end
	return api
end

local fuzz = editor(findT("RemoteFuzz.spec"))
fuzz.rep("\tRequestLeaveQueue = READY_SHAPE,\n", "\tRequestLeaveQueue = READY_SHAPE,\n\tMatchLoadedIn = READY_SHAPE, -- (2026-11-08) nothing to do on a server with no match receiver\n")
fuzz.done()

local tp = editor(findT("Teleport.spec"))
tp.rep([[		t.it("sends a stranger back at once and keeps a player the Admit hook lets in", function()
]], [[		-- (2026-11-08, the round's countdown) Loading is held open, then cut once everyone has loaded in
		local COUNTED = { RoundCountdown = 10, RoundCountdownWait = 20, RoundCountdownLead = 0.5 }
		local function counted(w: World): ({ any }, { number }, { any })
			local durations: { any } = {}
			local skips: { number } = {}
			local delays: { any } = {}
			w.Fake.SetPhaseDurations = function(_self: any, overrides: any)
				table.insert(durations, overrides)
			end
			w.Fake.SkipPhase = function(_self: any, after: number): boolean
				table.insert(skips, after)
				return true
			end
			w.Fake.GetPhase = function(): string
				return "Loading"
			end
			return durations, skips, delays
		end
		local function countOptions(delays: { any }, extra: { [string]: any }?): { [string]: any }
			local options: { [string]: any } = table.clone(COUNTED)
			options.Delay = function(seconds: number, fn: () -> ())
				table.insert(delays, { Seconds = seconds, Run = fn })
			end
			for key, value in extra or {} do
				options[key] = value
			end
			return options
		end

		t.it("the round's countdown: Loading held open, the count starts when everyone has loaded in, gone at Intro", function()
			local w = world()
			local durations, skips, delays = counted(w)
			launch(w, "M20", { 1, 2 })
			local one = w.Players.Add(1)
			local two = w.Players.Add(2)
			local r = receiver(w, "mock-server-1", countOptions(delays))
			t.expect((r:Run())).toBe(true)
			t.expect(durations).toEqual({ { Loading = 30.5 } }) -- the 20 s wait + 10 s + the 0.5 s lock lead
			t.expect(w.Attributes.RoundCountdown).toBe("Waiting")
			t.expect(r:GetState().Countdown).toBe("Waiting")
			t.expect(#skips).toBe(0)
			r:HandleLoadedIn(one)
			t.expect(#skips).toBe(0)
			r:HandleLoadedIn(one) -- once is enough
			t.expect(#skips).toBe(0)
			r:HandleLoadedIn(two)
			t.expect(skips).toEqual({ 10.5 })
			t.expect(w.Attributes.RoundCountdown).toBe("Running")
			r:HandleLoadedIn(two)
			t.expect(#skips).toBe(1)
			r:HandlePhaseChanged("Intro", "Loading")
			t.expect(w.Attributes.RoundCountdown).toBeNil()
			t.expect(r:GetState().Countdown).toBeNil()
		end)

		t.it("the round's countdown: a player already in when the match starts counts; a slow one holds it only for the wait", function()
			local w = world()
			local _, skips, delays = counted(w)
			launch(w, "M21", { 1 })
			local one = w.Players.Add(1)
			local r = receiver(w, "mock-server-1", countOptions(delays))
			r:HandleLoadedIn(one) -- before the match started
			t.expect((r:Run())).toBe(true)
			t.expect(skips).toEqual({ 10.5 })
			t.expect(w.Attributes.RoundCountdown).toBe("Running")

			local w2 = world()
			local _, skips2, delays2 = counted(w2)
			launch(w2, "M22", { 1, 2 })
			local first = w2.Players.Add(1)
			w2.Players.Add(2)
			local r2 = receiver(w2, "mock-server-2", countOptions(delays2))
			t.expect((r2:Run())).toBe(true)
			r2:HandleLoadedIn(first)
			t.expect(#skips2).toBe(0)
			t.expect(delays2[1].Seconds).toBe(20)
			delays2[1].Run() -- the wait is over: the count starts without player 2
			t.expect(skips2).toEqual({ 10.5 })
			t.expect(w2.Attributes.RoundCountdown).toBe("Running")
			delays2[1].Run() -- only once
			t.expect(#skips2).toBe(1)
		end)

		t.it("the round's countdown: a player who leaves no longer holds it up; a refused skip tries again, then gives up", function()
			local w = world()
			local _, skips, delays = counted(w)
			launch(w, "M23", { 1, 2 })
			local one = w.Players.Add(1)
			local two = w.Players.Add(2)
			local r = receiver(w, "mock-server-1", countOptions(delays))
			t.expect((r:Run())).toBe(true)
			r:HandleLoadedIn(one)
			r:HandlePlayerRemoving(two)
			t.expect(skips).toEqual({ 10.5 })

			local w2 = world()
			local _, _, delays2 = counted(w2)
			local tried = 0
			w2.Fake.SkipPhase = function(): boolean
				tried += 1
				return tried >= 3 -- inside a phase transition twice
			end
			launch(w2, "M24", { 1 })
			local solo = w2.Players.Add(1)
			local r2 = receiver(w2, "mock-server-2", countOptions(delays2))
			t.expect((r2:Run())).toBe(true)
			r2:HandleLoadedIn(solo)
			t.expect(tried).toBe(1)
			t.expect(w2.Attributes.RoundCountdown).toBe("Waiting")
			delays2[#delays2].Run()
			t.expect(tried).toBe(2)
			delays2[#delays2].Run()
			t.expect(tried).toBe(3)
			t.expect(w2.Attributes.RoundCountdown).toBe("Running")

			local w3 = world()
			local _, _, delays3 = counted(w3)
			w3.Fake.SkipPhase = function(): boolean
				return false
			end
			w3.Fake.GetPhase = function(): string
				return "Intro" -- too late: no countdown
			end
			launch(w3, "M25", { 1 })
			local late = w3.Players.Add(1)
			local r3 = receiver(w3, "mock-server-3", countOptions(delays3))
			t.expect((r3:Run())).toBe(true)
			r3:HandleLoadedIn(late)
			t.expect(w3.Attributes.RoundCountdown).toBeNil()
		end)

		t.it("the round's countdown: off (RoundCountdown 0) is PrematchHold as before, with no attribute", function()
			local w = world()
			local durations, skips, delays = counted(w)
			launch(w, "M26", { 1 })
			local one = w.Players.Add(1)
			w.Clock.Advance(6)
			local r = receiver(w, "mock-server-1", countOptions(delays, { RoundCountdown = 0, PrematchHold = 21, PrematchHoldMax = 20 }))
			t.expect((r:Run())).toBe(true)
			t.expect(durations).toEqual({ { Loading = 15 } })
			t.expect(w.Attributes.RoundCountdown).toBeNil()
			r:HandleLoadedIn(one)
			t.expect(#skips).toBe(0)
		end)

		t.it("sends a stranger back at once and keeps a player the Admit hook lets in", function()
]])
tp.done()

local v5 = editor(findT("EquipViewV5.spec"))
v5.rep([["Toast.Phone", "Templates.Card.Render",]], [["Toast.Phone", "Countdown.Phone", "Countdown.Ring", "Countdown.Number.Text", "Countdown.Number.Shadow", "Countdown.Caption", "Templates.Card.Render",]])
v5.rep([[	t.describe("EquipViewV5 flows", function()
]], [[	t.describe("the round's countdown (user 2026-11-08)", function()
		t.it("the controller's rule: Waiting, Running with the seconds until the pick locks (never below 0), nothing otherwise", function()
			local mode, left = EquipController.roundCountdown("Running", 110.5, 100)
			t.expect(mode).toBe("Running")
			t.expect(left).toBeCloseTo(10, 1e-6)
			t.expect((EquipController.roundCountdown("Waiting", 130.5, 100))).toBe("Waiting")
			t.expect(select(2, EquipController.roundCountdown("Waiting", 130.5, 100))).toBeNil()
			t.expect(select(2, EquipController.roundCountdown("Running", 100, 105))).toBe(0)
			t.expect((EquipController.roundCountdown(nil, 110.5, 100))).toBeNil()
			t.expect((EquipController.roundCountdown("Running", nil, 100))).toBeNil()
		end)

		t.it("shows nothing until the controller sends one; Waiting has its words and no number", function()
			withWorld(state(), function(world)
				live(world)
				local frame = find(world.Content, "Countdown") :: GuiObject
				t.expect(frame.Visible).toBe(false)
				t.expect(world.View:Inspect().Countdown).toBe(false)
				world.View:Countdown("Waiting", nil)
				run(world, DT)
				local info = world.View:Inspect()
				t.expect(frame.Visible).toBe(true)
				t.expect(info.CountdownCaption).toBe("WAITING FOR PLAYERS")
				t.expect((find(frame, "Number") :: GuiObject).Visible).toBe(false)
				world.View:Countdown(nil, nil)
				run(world, DT)
				t.expect(frame.Visible).toBe(false)
			end)
		end)

		t.it("Running shows the seconds left, rounded up, pops on every second and goes red for the last three", function()
			withWorld(state(), function(world)
				live(world)
				local frame = find(world.Content, "Countdown") :: GuiObject
				local number = find(frame, "Number") :: GuiObject
				local text = find(number, "Text") :: TextLabel
				local rest = (find(template(), "Screen.Board.Content.Countdown.Number") :: GuiObject).Size
				world.View:Countdown("Running", 10)
				run(world, DT)
				t.expect(text.Text).toBe("10")
				t.expect((find(number, "Shadow") :: TextLabel).Text).toBe("10")
				t.expect(world.View:Inspect().CountdownCaption).toBe("ROUND STARTS IN")
				t.expect(world.View:Inspect().CountdownNumber).toBe(10)
				t.expect(number.Size.X.Scale / rest.X.Scale).toBeGreaterThan(1.05)
				run(world, 0.3)
				t.expect(number.Size.X.Scale).toBeCloseTo(rest.X.Scale, 1e-6)
				world.View:Countdown("Running", 9.01)
				run(world, DT)
				t.expect(text.Text).toBe("10")
				world.View:Countdown("Running", 8.99)
				run(world, DT)
				t.expect(text.Text).toBe("9")
				t.expect(number.Size.X.Scale / rest.X.Scale).toBeGreaterThan(1.05)
				t.expect(text.TextColor3).toBe(Color3.new(1, 1, 1))
				world.View:Countdown("Running", 3)
				run(world, DT)
				t.expect(text.Text).toBe("3")
				t.expect(text.TextColor3).toBe(EquipViewV5.CountdownLastColor)
				t.expect((find(frame, "Ring") :: ImageLabel).ImageColor3).toBe(EquipViewV5.CountdownLastColor)
				world.View:Countdown("Running", 0)
				run(world, DT)
				t.expect(text.Text).toBe("1") -- the pick locks at 0: never a 0 on screen
			end)
		end)

		t.it("Close and the next open clear it; phones move it under the cards; the template keeps it hidden", function()
			withWorld(state(), function(world)
				live(world)
				local content = world.Content :: any
				local frame = content.Countdown :: GuiObject
				local rest = frame.Position
				world.View:Countdown("Running", 5)
				run(world, DT)
				world.View:Close(world.T)
				t.expect(frame.Visible).toBe(false)
				t.expect(world.View:Inspect().CountdownMode).toBeNil()
				open(world, "Respawn")
				run(world, 0.8)
				t.expect(frame.Visible).toBe(false)
				world.View.ForcePhone = true
				run(world, DT)
				t.expect(frame.Position.X.Scale * 1920).toBeCloseTo(EquipViewV5.PhoneLayout.CountdownX, 1e-3)
				t.expect(frame.Position.Y.Scale * 1080).toBeCloseTo(EquipViewV5.PhoneLayout.CountdownY, 1e-3)
				world.View.ForcePhone = false
				run(world, DT)
				t.expect(frame.Position).toBe(rest)
			end)
			t.expect((find(template(), "Screen.Board.Content.Countdown") :: GuiObject).Visible).toBe(false)
		end)
	end)

	t.describe("EquipViewV5 flows", function()
]])
v5.done()

local DevTools = game:GetService("ServerStorage").DevTools
local FreshRequire = loadstring(DevTools.FreshRequire.Source)()
local out = {}
for _, filter in { "Equip", "Teleport" } do
	local summary = FreshRequire.new():Require(DevTools.TestRunner).RunDetailed({ Filter = filter })
	table.insert(out, summary.Report)
	for i, failure in summary.Failures or {} do
		if i > 10 then break end
		table.insert(out, "  FAIL " .. tostring(failure.Name) .. "\n    " .. string.sub(tostring(failure.Message), 1, 500))
	end
end
return table.concat(out, "\n")