--!strict
-- Loading/LoadingV2 (2026-10-11, reference/loading_screen_v2/PLAN.md): loading screen v2 (ReplicatedFirst.LoadingScreen.V2
-- on ReplicatedFirst.LoadingGuiV2). The template's part contract; the pure beats (the letters fly in and tumble out,
-- the fill, the logo pop, typing, the dev's hop, the bubble's line); then Manual screens driven by StepAt: the card,
-- the logo, the tip bubble, no reveal before loading is done, the reveal (Revealing / Done) after the logo has shown,
-- the 5-tap secret, the crosshair shot, Studio's Short mode, and the core's Style switch; (2026-10-12, live fix) the
-- core's Reduce Motion switch (HonorReducedMotion: Roblox's setting ignored unless it is on; v2 asks the core).

local ReplicatedFirst = game:GetService("ReplicatedFirst")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local module = ReplicatedFirst:FindFirstChild("LoadingScreen")
local template = ReplicatedFirst:FindFirstChild("LoadingGuiV2")
local v2Module = if module ~= nil then module:FindFirstChild("V2") else nil

local STEP = 1 / 30

local PARTS = {
	"Fader", "Fader.Backdrop", "Fader.Backdrop.GlowA", "Fader.Backdrop.InkLeft", "Fader.Backdrop.Vignette", "Fader.Board",
	"Fader.Board.Card.Spot", "Fader.Board.Card.Bloom", "Fader.Board.Card.Ring", "Fader.Board.Card.Caption",
	"Fader.Board.Card.N.Sil", "Fader.Board.Card.N.Rim", "Fader.Board.Card.N.Clip.Art", "Fader.Board.Card.N.Shine",
	"Fader.Board.Card.L.Sil", "Fader.Board.Card.L.Clip.Art", "Fader.Board.Card.Ghosts.GhostN1", "Fader.Board.Card.Drops.Drop12",
	"Fader.Board.Logo.Zoom", "Fader.Board.Logo.Ink.Art", "Fader.Board.Logo.Shot.Shine", "Fader.Board.Logo.Reticle",
	"Fader.Board.Logo.OButton", "Fader.Board.Logo.Drops.Drop14", "Fader.Board.Splat.Main", "Fader.Board.Splat.Drip3",
	"Fader.Board.Dev.Sil", "Fader.Board.Dev.Rim", "Fader.Board.Dev.Color", "Fader.Board.Dev.Hit",
	"Fader.Board.Bubble.Pill", "Fader.Board.Bubble.Text", "Fader.Board.Bubble.Tag", "Fader.Board.Bubble.Pop",
	"Fader.Board.Loading.Label", "Fader.Board.Loading.Percent", "Fader.Board.Loading.Bar.Fill.Stripes",
	"Fader.Board.Loading.Bar.Head", "Fader.Board.Loading.Status",
}

local function find(root: Instance, path: string): Instance?
	local node: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		if node == nil then
			return nil
		end
		node = (node :: Instance):FindFirstChild(part)
	end
	return node
end

return function(t: TestKit.Context)
	if module == nil or template == nil or v2Module == nil then
		t.skip("no ReplicatedFirst.LoadingScreen.V2 / LoadingGuiV2 in this place", function() end)
		return
	end
	local LoadingScreen = require(module) :: any
	local V2 = require(v2Module) :: any
	local T = V2.T

	local function newScreen(options: { [string]: any }?): (any, Folder)
		local holder = Instance.new("Folder")
		local o: { [string]: any } = {
			TemplateV2 = template, Parent = holder, Manual = true, Mode = "Full", Reduced = false, Low = false,
			Watch = true, Dev = "Liam", Rare = false, Seed = 7,
			Loaded = function(): boolean
				return true
			end,
			BootState = function(): string?
				return "Ready"
			end,
		}
		for k, v in options or {} do
			o[k] = v
		end
		return V2.new(o, LoadingScreen._core), holder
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

	t.describe("the template ReplicatedFirst.LoadingGuiV2", function()
		t.it("has every part V2 finds by name", function()
			local missing = {}
			for _, path in PARTS do
				if find(template :: Instance, path) == nil then
					table.insert(missing, path)
				end
			end
			t.expect(missing).toEqual({})
		end)

		t.it("sets every picture except the dev's (the avatar is set at runtime)", function()
			local bad = {}
			for _, d in (template :: Instance):GetDescendants() do
				if d:IsA("ImageLabel") and not (d.Parent ~= nil and d.Parent.Name == "Dev" and d.Name ~= "Glow") then
					if string.match(d.Image, "^rbxassetid://[1-9]%d+$") == nil then
						table.insert(bad, d:GetFullName())
					end
				end
			end
			t.expect(bad).toEqual({})
		end)

		t.it("is off in the template, full bleed, above everything, and blocks clicks to the lobby", function()
			local gui = template :: ScreenGui
			t.expect(gui.Enabled).toBe(false)
			t.expect(gui.ResetOnSpawn).toBe(false)
			t.expect(gui.IgnoreGuiInset).toBe(true)
			t.expect(gui.DisplayOrder).toBeGreaterThan(100)
			t.expect((find(gui, "Fader") :: GuiObject).Active).toBe(true)
			local home = (find(gui, "Fader.Board.Card.N") :: Instance):GetAttribute("Home")
			t.expect(typeof(home)).toBe("Vector2")
		end)
	end)

	t.describe("the beats (pure)", function()
		local home = Vector2.new(839, 454)
		t.it("flies a letter in from off-screen, lands it home by the fly time, then tumbles it out", function()
			local start = V2.letterPose("N", 0.001, home)
			t.expect(start.X).toBeLessThan(0)
			t.expect(start.Y).toBeGreaterThan(1080)
			local landed = V2.letterPose("N", T.Fly, home)
			t.expect(landed.X).toBeCloseTo(home.X, 1e-3)
			t.expect(landed.Y).toBeCloseTo(home.Y, 1e-3)
			local still = V2.letterPose("N", T.SettleEnd + 0.05, home)
			t.expect(still.Rotation).toBeCloseTo(0, 1e-6)
			local gone = V2.letterPose("N", T.ExitStart + T.ExitDur, home)
			t.expect(gone.X).toBeLessThan(-400)
			local l = V2.letterPose("L", T.ExitStart + T.ExitDur, Vector2.new(1132, 452))
			t.expect(l.X).toBeGreaterThan(2400)
		end)

		t.it("fills white from the bottom up between FillStart and FillEnd", function()
			t.expect(V2.fillAt(T.FillStart)).toBe(0)
			t.expect(V2.fillAt((T.FillStart + T.FillEnd) / 2)).toBeCloseTo(0.5, 1e-6)
			t.expect(V2.fillAt(T.FillEnd)).toBe(1)
		end)

		t.it("pops the logo 0.86 -> 1.035 -> 1", function()
			t.expect(V2.logoScale(0)).toBeCloseTo(0.86, 1e-6)
			t.expect(V2.logoScale(0.18)).toBeCloseTo(1.035, 1e-6)
			t.expect(V2.logoScale(0.5)).toBeCloseTo(1, 1e-6)
		end)

		t.it("types 44 characters a second, then shows the whole line", function()
			t.expect(V2.typed("Hello there", 0.05)).toBe(0)
			t.expect(V2.typed("Hello there", 0.1 + 5 / 44 + 0.001)).toBe(5)
			t.expect(V2.typed("Hello there", 2)).toBe(-1)
		end)

		t.it("hops the dev on a tap and settles", function()
			local up = V2.hop(0.15, { 0 })
			t.expect(up).toBeGreaterThan(20)
			local after = V2.hop(1, { 0 })
			t.expect(after).toBe(0)
		end)

		t.it("shows the latest line that has started", function()
			local entries = { { At = 1, Text = "a", Kind = "dev" }, { At = 3, Text = "b", Kind = "tip" } }
			t.expect(V2.line(entries, 0.5)).toBeNil()
			t.expect((V2.line(entries, 2) :: any).Text).toBe("a")
			t.expect((V2.line(entries, 3.5) :: any).Text).toBe("b")
		end)
	end)

	t.describe("a screen (Manual, StepAt)", function()
		t.it("plays the card, then the logo, and talks in the bubble", function()
			local screen, holder = newScreen()
			screen:StepAt(0)
			local info = screen:Inspect()
			t.expect(info.Style).toBe("V2")
			t.expect(info.Phase).toBe("Card")
			t.expect(info.Dev).toBe("Liam")
			run(screen, STEP, 1.2)
			t.expect(screen:Inspect().Line).toBe(V2.Devs[1].Lines[1])
			run(screen, 1.2 + STEP, T.GameAt + 0.2)
			t.expect(screen:Inspect().Phase).toBe("Idle")
			t.expect(screen.Gui.Fader.Board.Logo.Visible).toBe(true)
			t.expect(screen.Gui.Fader.Board.Card.Visible).toBe(false)
			screen:Destroy()
			holder:Destroy()
		end)

		t.it("never reveals before loading is done; reveals after the logo has shown 1.2 s and the bar is full", function()
			local screen, holder = newScreen({
				BootState = function(): string?
					return "Booting"
				end,
			})
			local fired: { string } = {}
			screen.Revealing:Connect(function()
				table.insert(fired, "Revealing")
			end)
			screen.Done:Connect(function()
				table.insert(fired, "Done")
			end)
			run(screen, 0, 6)
			t.expect(screen:Inspect().ReadyAt).toBeNil()
			t.expect(screen:IsHolding()).toBe(true)
			finishAll(screen)
			local readyAt: number? = nil
			run(screen, 6 + STEP, 12, function(at: number)
				if readyAt == nil and not screen:IsDone() and screen:Inspect().ReadyAt ~= nil then
					readyAt = at
				end
			end)
			task.wait()
			t.expect(readyAt).never.toBeNil()
			t.expect(readyAt :: number).toBeGreaterThanOrEqual(T.GameAt + T.MinAfterLogo)
			t.expect(fired).toEqual({ "Revealing", "Done" })
			t.expect(screen:IsDone()).toBe(true)
			t.expect(screen.Gui.Parent).toBeNil()
			holder:Destroy()
		end)

		t.it("answers taps and shows the secret on the fifth", function()
			local screen, holder = newScreen()
			run(screen, 0, 4)
			for i = 1, 4 do
				screen:Tap()
				screen:StepAt(4 + i * 0.3)
				t.expect(screen:Inspect().Line).toBe(V2.TapLines[i])
			end
			screen:Tap()
			screen:StepAt(5.8)
			local info = screen:Inspect()
			t.expect(info.Secret).toBe(true)
			t.expect(info.Line).toBe(V2.Devs[1].Secret)
			screen:Destroy()
			holder:Destroy()
		end)

		t.it("fires the crosshair shot only once the logo is up", function()
			local screen, holder = newScreen()
			run(screen, 0, 1)
			screen:Shoot()
			t.expect(screen:Inspect().Shot).toBe(false)
			run(screen, 1 + STEP, T.GameAt + 0.5)
			screen:Shoot()
			screen:StepAt(T.GameAt + 0.8)
			local info = screen:Inspect()
			t.expect(info.Shot).toBe(true)
			t.expect(info.Line).toBe(V2.ShotLine)
			screen:Destroy()
			holder:Destroy()
		end)

		t.it("Studio's Short mode skips the card and reveals soon after (no minimum time)", function()
			local screen, holder = newScreen({ Mode = "Short", MinSeconds = 0 })
			finishAll(screen)
			local doneAt: number? = nil
			run(screen, 0, 6, function(at: number)
				if doneAt == nil and screen:IsDone() then
					doneAt = at
				end
			end)
			t.expect(doneAt).never.toBeNil()
			t.expect(doneAt :: number).toBeLessThan(4.5)
			holder:Destroy()
		end)

		t.it("stays up at least 10 s even when loading is done at once, the bar filling over the whole time", function()
			local screen, holder = newScreen()
			finishAll(screen)
			t.expect(screen:Inspect().MinSeconds).toBe(10)
			local doneAt: number? = nil
			local half: number? = nil
			run(screen, 0, 12, function(at: number)
				if half == nil and at >= 5 then
					half = screen:Inspect().Fill
				end
				if doneAt == nil and screen:IsDone() then
					doneAt = at
				end
			end)
			t.expect(half :: number).toBeLessThan(0.65) -- not full half way: it fills over the 10 s
			t.expect(half :: number).toBeGreaterThan(0.35)
			t.expect(doneAt).never.toBeNil()
			t.expect(doneAt :: number).toBeGreaterThanOrEqual(10 - STEP)
			t.expect(doneAt :: number).toBeLessThan(10.6)
			holder:Destroy()
		end)

		t.it("takes the minimum from MinSeconds when given", function()
			local screen, holder = newScreen({ MinSeconds = 6 })
			finishAll(screen)
			local doneAt: number? = nil
			run(screen, 0, 9, function(at: number)
				if doneAt == nil and screen:IsDone() then
					doneAt = at
				end
			end)
			t.expect(doneAt :: number).toBeGreaterThanOrEqual(6 - STEP)
			t.expect(doneAt :: number).toBeLessThan(6.6)
			holder:Destroy()
		end)

		t.it("picks Night when asked, with his own lines", function()
			local screen, holder = newScreen({ Dev = "Night" })
			run(screen, 0, 1.2)
			local info = screen:Inspect()
			t.expect(info.Dev).toBe("Night")
			t.expect(info.Line).toBe(V2.Devs[2].Lines[1])
			screen:Destroy()
			holder:Destroy()
		end)
	end)

	t.describe("the core's Style switch", function()
		t.it("is V2 in this place (unless the module's Style attribute says V1)", function()
			local attr = (module :: Instance):GetAttribute("Style")
			t.expect(LoadingScreen.Style()).toBe(if attr == "V1" then "V1" else "V2")
			t.expect(LoadingScreen.TemplateName()).toBe(if attr == "V1" then "LoadingGui" else "LoadingGuiV2")
		end)
	end)

	t.describe("the core's Reduce Motion switch (2026-10-12, live fix: ignored game-wide)", function()
		t.it("ignores Roblox's Reduce Motion unless HonorReducedMotion is on; an explicit Reduced option wins", function()
			-- switch off, no option: full motion even when Roblox says Reduce Motion (the user's live Player)
			t.expect(LoadingScreen.resolveReduced(nil, false, true)).toBe(false)
			t.expect(LoadingScreen.resolveReduced(nil, false, false)).toBe(false)
			t.expect(LoadingScreen.resolveReduced(nil, false, nil)).toBe(false)
			-- the rollback (switch on): Roblox's setting decides
			t.expect(LoadingScreen.resolveReduced(nil, true, true)).toBe(true)
			t.expect(LoadingScreen.resolveReduced(nil, true, false)).toBe(false)
			t.expect(LoadingScreen.resolveReduced(nil, true, nil)).toBe(false)
			-- options.Reduced wins either way
			t.expect(LoadingScreen.resolveReduced(true, false, false)).toBe(true)
			t.expect(LoadingScreen.resolveReduced(false, true, true)).toBe(false)
		end)

		t.it("reads the switch from the module's attribute, and v2 without a Reduced option asks the core", function()
			local attr = (module :: Instance):GetAttribute("HonorReducedMotion")
			t.expect(typeof(attr)).toBe("boolean")
			t.expect(LoadingScreen.HonorsReducedMotion()).toBe(attr == true)
			local core = LoadingScreen._core
			t.expect(type(core.ReducedMotion)).toBe("function")
			local function reducedWith(useCore: any): boolean
				local holder = Instance.new("Folder")
				local screen = V2.new({
					TemplateV2 = template, Parent = holder, Manual = true, Mode = "Full", Low = false, Watch = true, Dev = "Liam",
					Rare = false, Seed = 7,
					Loaded = function(): boolean
						return true
					end,
					BootState = function(): string?
						return "Ready"
					end,
				}, useCore)
				local reduced = screen:Inspect().Reduced
				screen:Destroy()
				holder:Destroy()
				return reduced
			end
			if attr ~= true then
				t.expect(core.ReducedMotion()).toBe(false)
				t.expect(reducedWith(core)).toBe(false) -- switch off: the full motion
			end
			local asking: { [string]: any } = table.clone(core)
			asking.ReducedMotion = function(): boolean
				return true
			end
			t.expect(reducedWith(asking)).toBe(true) -- v2 follows the core's answer
		end)
	end)
end
