--!strict
-- Title looks, wave 2 set C1 (titles build, helper C1, 2026-10-12; CONTRACT §3 look module): BubblegumPop,
-- TidalWave, ToxicOoze, Inferno, Glitch, HoloFoil and CosmicOrbit load as themselves, run a 10 s sweep on the Preview
-- and Row surfaces without a Draw / Build error, stay inside the object budget (<= 80 GuiObjects at Size 32 for a 4 and
-- an 8 letter name), and clean up on Destroy. Inferno's Rig makes / removes its ember emitter; HoloFoil follows SetCam.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Titles = StarterPlayer.StarterPlayerScripts.Client.UI.Titles
local TitleRender = require(Titles.TitleRender)

local IDS = { "BubblegumPop", "TidalWave", "ToxicOoze", "Inferno", "Glitch", "HoloFoil", "CosmicOrbit" }
local NAMES = { "Liam", "Splatter" }
local BUDGET = 80 -- GuiObjects per title at Size 32 (CONTRACT / LOOK_GUIDE §6)

local function waitReady(r: any): boolean
	local deadline = os.clock() + 6
	while not r.Ready and os.clock() < deadline do
		task.wait(0.03)
	end
	return r.Ready
end

-- 300 steps over t = 0..10 s; returns the peak GuiObject count (pools and name labels only grow, so the count after
-- the sweep is the peak).
local function sweep(r: any): number
	for i = 0, 300 do
		r:Step(i / 30, 1 / 30, "Full")
	end
	return r:Stats().GuiObjects
end

return function(t: TestKit.Context)
	local holder: Frame

	t.beforeEach(function()
		holder = Instance.new("Frame")
	end)

	t.afterEach(function()
		holder:Destroy()
	end)

	t.it("loads every C1 look as itself (Standard size class)", function()
		local folder = Titles:FindFirstChild("Looks") :: Folder
		for _, id in IDS do
			local module = folder:FindFirstChild(id)
			t.expect(module ~= nil and module:IsA("ModuleScript")).toBe(true)
			local look = require(module :: ModuleScript) :: any
			t.expect(look.Id).toBe(id)
			t.expect(typeof(look.Font)).toBe("Font")
			t.expect(look.SizeClass).toBe("Standard")
			t.expect(TitleRender.Look(id).Id).toBe(id)
		end
	end)

	t.it("runs a 10 s Preview sweep without errors, inside the object budget", function()
		for _, id in IDS do
			for _, name in NAMES do
				local r = TitleRender.new(holder, id, name, { Size = 32, Surface = "Preview" })
				t.expect(r.LookId).toBe(id)
				t.expect(waitReady(r)).toBe(true)
				local peak = sweep(r)
				t.expect((r :: any)._errored == true).toBe(false)
				t.expect(r.Root.Visible).toBe(true)
				if peak > BUDGET then
					error(string.format("%s '%s': %d GuiObjects (budget %d)", id, name, peak, BUDGET))
				end
				r:Destroy()
			end
		end
	end)

	t.it("builds and steps on the Row surface", function()
		for _, id in IDS do
			local r = TitleRender.new(holder, id, "Liam", { Size = 22, Surface = "Row" })
			t.expect(waitReady(r)).toBe(true)
			local peak = sweep(r)
			t.expect((r :: any)._errored == true).toBe(false)
			t.expect(r.Root.Visible).toBe(true)
			t.expect(peak <= BUDGET).toBe(true)
			r:Step(5.4, 1 / 30, "Lite")
			t.expect(r:Stats().PainterVisible).toBe(0)
			r:Destroy()
		end
	end)

	t.it("cleans up on Destroy", function()
		for _, id in IDS do
			local r = TitleRender.new(holder, id, "Liam", { Size = 32, Surface = "Overhead" })
			t.expect(waitReady(r)).toBe(true)
			r:Step(0.3, 1 / 30, "Full")
			r:Step(5.4, 1 / 30, "Full")
			t.expect(#holder:GetChildren()).toBe(1)
			r:Destroy()
			t.expect(#holder:GetChildren()).toBe(0)
			r:Step(5.5, 1 / 30, "Full") -- no error after Destroy
		end
	end)

	t.it("Inferno's Rig adds an ember emitter at the title base and removes it on cleanup", function()
		local look = TitleRender.Look("Inferno")
		t.expect(type(look.Rig)).toBe("function")
		local part = Instance.new("Part")
		local head = Instance.new("Attachment")
		head.Name = "HeadTop"
		head.Parent = part
		local ctx = { State = {} }
		local cleanup = (look.Rig :: any)(ctx, { HeadTop = head })
		t.expect(type(cleanup)).toBe("function")
		t.expect(ctx.State.rig).toBe(true)
		local emitter = part:FindFirstChildWhichIsA("ParticleEmitter", true)
		t.expect(emitter ~= nil).toBe(true)
		cleanup()
		t.expect(ctx.State.rig).toBe(false)
		t.expect(part:FindFirstChildWhichIsA("ParticleEmitter", true)).toBeNil()
		t.expect(#part:GetChildren()).toBe(1)
		part:Destroy()
	end)

	t.it("HoloFoil's foil follows the camera turn", function()
		local r = TitleRender.new(holder, "HoloFoil", "Liam", { Size = 32, Surface = "Overhead" })
		t.expect(waitReady(r)).toBe(true)
		r:Step(5, 1 / 30, "Full")
		local state = (r :: any)._ctx.State
		local still = state.fill.Shift
		r:SetCam(0.5)
		r:Step(5, 1 / 30, "Full")
		t.expect(math.abs(state.fill.Shift - still - 0.3) < 0.01).toBe(true)
		t.expect(math.abs(state.edge.Shift + state.fill.Shift) < 1e-9).toBe(true)
		r:Destroy()
	end)
end
