local m = game.ServerStorage.Tests.Lobby["LobbyHudPolished.spec"]
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return #s .. " " .. h end
local old = m.Source
assert(sum(old) == "58022 532900377", "spec changed: " .. sum(old))
local ANCHOR = [==[		t.it("layouts (PLAN §8): PC, 21:9, tablet, two phones, TV: inside the screen, factors, touch targets >= 44 pt", function()
]==]
local INSERT = [==[		t.it("the 11-05 bar (2026-11-05, build/v2): icons rest on one row, a lit tab lifts gui LightLift px (unset = 24.5), the strip is a white picture under its UIGradient", function()
			local real = template()
			if real == nil or real:GetAttribute("BarDesign") == nil then
				return -- the 11-05 bar isn't the live template
			end
			local TAB_H = 97.8 -- design px of a tab cell (Figma 1256:393: 124 x 97.8)
			local function lift(attrs: { [string]: any }): (number, { number })
				local gui, binder, _c, _e, clock = bind(attrs)
				run(binder, clock, 0.1)
				local rest: { number } = {}
				for _, name in TABS do
					table.insert(rest, at(gui, "Hotbar.Categories." .. name .. "Btn.Icon").Position.Y.Scale)
				end
				local loadout = UiFx.Get(at(gui, "Hotbar.Categories.LoadoutBtn")) :: any
				loadout.StateChanged:Fire("Hot")
				run(binder, clock, 0.4)
				t.expect(binder:Inspect().Light.On).toBeCloseTo(1, 1e-3)
				local lit = at(gui, "Hotbar.Categories.LoadoutBtn.Icon").Position.Y.Scale
				done(gui, binder)
				return (rest[1] - lit) * TAB_H, rest
			end
			-- the template's own LightLift (29.3): every icon rests on the same row, LOADOUT rises 29.3 px to where Figma draws it
			local up, rest = lift({ LitRest = "None", DimTabs = false })
			t.expect(real:GetAttribute("LightLift")).toBeCloseTo(29.3, 1e-6)
			for k = 2, #rest do
				t.expect(rest[k]).toBeCloseTo(rest[1], 1e-3)
			end
			t.expect(up).toBeCloseTo(29.3, 0.05)
			-- unset: Motion's 24.5, as before the 11-05 bar
			local up0 = lift({ LitRest = "None", DimTabs = false, LightLift = false })
			t.expect(up0).toBeCloseTo(Motion.Light.Lift, 0.05)
			-- the strip: a white picture coloured by a vertical UIGradient (transparent top -> dark bottom), the even 124 px tabs
			local copy = sample()
			local plate = at(copy, "Hotbar.Plate")
			t.expect(plate:IsA("ImageLabel")).toBe(true)
			local gradient = plate:FindFirstChildOfClass("UIGradient")
			t.expect(gradient ~= nil).toBe(true)
			t.expect((gradient :: UIGradient).Rotation).toBe(90)
			local keys = (gradient :: UIGradient).Transparency.Keypoints
			t.expect(keys[1].Value).toBeCloseTo(1, 1e-3)
			t.expect(keys[#keys].Value).toBeCloseTo(0.03, 1e-3)
			local widths: { number } = {}
			for _, name in TABS do
				table.insert(widths, at(copy, "Hotbar.Categories." .. name .. "Btn").Size.X.Scale)
			end
			for k = 2, #widths do
				t.expect(widths[k]).toBeCloseTo(widths[1], 1e-4)
			end
			copy:Destroy()
		end)

]==]
local i = string.find(old, ANCHOR, 1, true)
assert(i ~= nil and string.find(old, ANCHOR, i + 1, true) == nil, "anchor not unique")
local new = string.sub(old, 1, i - 1) .. INSERT .. string.sub(old, i)
if sum(new) ~= "60477 2398649770" then return "MISMATCH " .. sum(new) end
_G.V2SpecOld = old
m.Source = new
return "pushed " .. sum(m.Source)
