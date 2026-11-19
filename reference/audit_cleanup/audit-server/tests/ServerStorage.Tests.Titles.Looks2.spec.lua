--!strict
-- Title looks, wave 2 (titles build, helper C2, 2026-10-12; CONTRACT §3 look module): Developer (Standard) and the
-- Set 2 showcase looks NebulaDrift, HighRoller, RoyalFireworks, GoldRush, FangCrest, BloodMoon. Each look loads, builds
-- through TitleRender on a Preview surface, steps 300 times over t 0..10 s without a Build/Draw error and inside its
-- object budget (Standard ~80, Showcase ~110 GuiObjects at Size 32), builds on the Row surface, and Destroy cleans up.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Titles = StarterPlayer.StarterPlayerScripts.Client.UI.Titles
local TitleRender = require(Titles.TitleRender)

local IDS = { "Developer", "NebulaDrift", "HighRoller", "RoyalFireworks", "GoldRush", "FangCrest", "BloodMoon" }
local BUDGET = { Standard = 80, Showcase = 110 }

local function waitReady(r: any): boolean
	local deadline = os.clock() + 6
	while not r.Ready and os.clock() < deadline do
		task.wait(0.03)
	end
	return r.Ready
end

return function(t: TestKit.Context)
	local holder: Frame

	t.beforeEach(function()
		holder = Instance.new("Frame")
	end)

	t.afterEach(function()
		holder:Destroy()
	end)

	t.it("requires every look module with the contract fields", function()
		for _, id in IDS do
			local module = Titles.Looks:FindFirstChild(id)
			t.expect(module ~= nil and module:IsA("ModuleScript")).toBe(true)
			local look = require(module :: ModuleScript) :: any
			t.expect(look.Id).toBe(id)
			t.expect(typeof(look.Font)).toBe("Font")
			t.expect(look.SizeClass).toBe(if id == "Developer" then "Standard" else "Showcase")
			t.expect(type(look.Draw)).toBe("function")
			t.expect(TitleRender.Look(id).Id).toBe(id)
		end
	end)

	t.it("steps t 0..10 s on a Preview surface without errors, inside the object budget", function()
		for _, id in IDS do
			for _, name in { "Liam", "Jonathan" } do -- the budget is for 4-8 letter names
				local r = TitleRender.new(holder, id, name, { Size = 32, Surface = "Preview" })
				t.expect(waitReady(r)).toBe(true)
				local seen = 0
				for i = 0, 299 do
					r:Step(i * 10 / 299, 10 / 299, "Full")
					if i % 10 == 0 then
						seen = math.max(seen, r:Stats().PainterVisible)
					end
				end
				local stats = r:Stats()
				t.expect(r.LookId).toBe(id)
				t.expect((r :: any)._errored).toBe(false)
				t.expect(seen).toBeGreaterThan(0)
				t.expect(stats.GuiObjects <= BUDGET[TitleRender.Look(id).SizeClass or "Standard"]).toBe(true)
				-- a replayed sweep reuses the pools
				for i = 0, 299 do
					r:Step(i * 10 / 299, 10 / 299, "Full")
				end
				t.expect(r:Stats().Total).toBe(stats.Total)
				r:Destroy()
			end
		end
	end)

	t.it("builds on the Row surface", function()
		for _, id in IDS do
			local r = TitleRender.new(holder, id, "Liam", { Size = 22, Surface = "Row" })
			t.expect(waitReady(r)).toBe(true)
			for i = 0, 90 do
				r:Step(i / 15, 1 / 15, "Full")
			end
			t.expect((r :: any)._errored).toBe(false)
			t.expect(r.Root.Visible).toBe(true)
			t.expect(r:Stats().GuiObjects <= BUDGET[TitleRender.Look(id).SizeClass or "Standard"]).toBe(true)
			r:Step(6, 1 / 15, "Lite")
			t.expect(r:Stats().PainterVisible).toBe(0)
			t.expect((r :: any)._errored).toBe(false)
			r:Destroy()
		end
	end)

	t.it("cleans up on Destroy", function()
		for _, id in IDS do
			local r = TitleRender.new(holder, id, "Liam", { Size = 32, Surface = "Overhead" })
			t.expect(waitReady(r)).toBe(true)
			r:Step(5.4, 1 / 60, "Full")
			t.expect(#holder:GetChildren()).toBe(1)
			r:Destroy()
			t.expect(#holder:GetChildren()).toBe(0)
			t.expect(r.Ready).toBe(false)
			r:Step(5.5, 1 / 60, "Full") -- no error after Destroy
		end
	end)
end
