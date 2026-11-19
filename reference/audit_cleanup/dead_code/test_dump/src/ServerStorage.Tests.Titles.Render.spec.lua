--!strict
-- Titles render core (titles build, helper B1, 2026-10-12; CONTRACT §3 "Render API"): fallback look, async layout,
-- LOD (Lite skips the painter, Off hides), pooled steady state within the object budget, per-letter labels only while
-- letters move, and Destroy cleaning up.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Titles = StarterPlayer.StarterPlayerScripts.Client.UI.Titles
local TitleRender = require(Titles.TitleRender)
local TitleText = require(Titles.TitleText)

local LOOKS = { "FrostGlint", "GoldVolt", "FreshInk" }
local BUDGET = 90 -- GuiObjects per title at the overhead size (CONTRACT: ~80)

local function waitReady(r: any): boolean
	local deadline = os.clock() + 6
	while not r.Ready and os.clock() < deadline do
		task.wait(0.03)
	end
	return r.Ready
end

local function painterVisible(r: any): number
	return r:Stats().PainterVisible
end

return function(t: TestKit.Context)
	local holder: Frame

	t.beforeEach(function()
		holder = Instance.new("Frame")
	end)

	t.afterEach(function()
		holder:Destroy()
	end)

	t.it("falls back to a plain name for an unknown id", function()
		local r = TitleRender.new(holder, "NotATitle", "Liam", { Size = 32, Surface = "Overhead" })
		t.expect(r.LookId).toBe("Fallback")
		t.expect(waitReady(r)).toBe(true)
		r:Step(1, 1 / 60, "Full")
		t.expect(r.Root.Visible).toBe(true)
		t.expect(r.Width).toBeGreaterThan(20)
		t.expect(r.Height).toBeGreaterThan(20)
		local w, h = TitleRender.Bounds("NotATitle")
		t.expect(w).toBe(10)
		t.expect(h).toBe(4.375)
		r:Destroy()
	end)

	t.it("loads the three core looks", function()
		for _, id in LOOKS do
			t.expect(TitleRender.Look(id).Id).toBe(id)
		end
	end)

	t.it("hides at LOD Off and before equip, and Lite skips the painter but keeps the name", function()
		local r = TitleRender.new(holder, "FrostGlint", "Liam", { Size = 32, Surface = "Overhead" })
		t.expect(waitReady(r)).toBe(true)
		r:Step(5.4, 1 / 60, "Full")
		t.expect(r.Root.Visible).toBe(true)
		t.expect(painterVisible(r)).toBeGreaterThan(0)
		r:Step(5.4, 1 / 60, "Lite")
		t.expect(r.Root.Visible).toBe(true)
		t.expect(painterVisible(r)).toBe(0)
		t.expect((r.Root:FindFirstChild("Name") :: Frame).Visible).toBe(true)
		r:Step(5.4, 1 / 60, "Off")
		t.expect(r.Root.Visible).toBe(false)
		r:Step(-1, 1 / 60, "Full")
		t.expect(r.Root.Visible).toBe(false)
		r:Destroy()
	end)

	t.it("stays inside its pools: a replayed sweep creates nothing new, within the object budget", function()
		for _, id in LOOKS do
			local r = TitleRender.new(holder, id, "Liam", { Size = 32, Surface = "Overhead" })
			t.expect(waitReady(r)).toBe(true)
			local function sweep()
				for i = 0, 240 do
					r:Step(i / 30, 1 / 30, "Full")
				end
			end
			sweep()
			local first = r:Stats()
			sweep()
			local second = r:Stats()
			t.expect(second.Total).toBe(first.Total)
			t.expect(second.GuiObjects <= BUDGET).toBe(true)
			r:Destroy()
		end
	end)

	t.it("uses per-letter labels only while letters move", function()
		local root = Instance.new("Frame")
		root.Parent = holder
		local font = Font.new("rbxasset://fonts/families/FredokaOne.json")
		local N = TitleText.new(root, "Liam", { Font = font, TextSize = 39, PerLetter = true, Em = 1.205 })
		local deadline = os.clock() + 6
		while not N.Ready and os.clock() < deadline do
			task.wait(0.03)
		end
		t.expect(N.Ready).toBe(true)
		t.expect(N.Count).toBe(4)
		t.expect(N:LetterX(1) < N:LetterX(4)).toBe(true)
		N:SetStroke(3, Color3.new(0, 0, 1))
		N:Flush()
		local function shown(): number
			local n = 0
			for _, d in N.Frame:GetChildren() do
				if d:IsA("TextLabel") and d.Visible then
					n += 1
				end
			end
			return n
		end
		t.expect(shown()).toBe(2) -- word mode: stroke + fill
		N:SetLetters(function(i)
			return { dy = -i }
		end)
		N:Flush()
		t.expect(shown()).toBe(8) -- 4 letters x (stroke + fill)
		N:SetLetters(nil)
		N:Flush()
		t.expect(shown()).toBe(2)
		N:Destroy()
	end)

	t.it("cleans up on Destroy", function()
		local r = TitleRender.new(holder, "GoldVolt", "Liam", { Size = 32, Surface = "Row" })
		t.expect(waitReady(r)).toBe(true)
		r:Step(5.4, 1 / 60, "Full")
		t.expect(#holder:GetChildren()).toBe(1)
		r:Destroy()
		t.expect(#holder:GetChildren()).toBe(0)
		t.expect(r.Ready).toBe(false)
		r:Step(5.5, 1 / 60, "Full") -- no error after Destroy
		r:Destroy()
	end)
end
