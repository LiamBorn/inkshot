local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
_G.FPP = _G.FPP or {}
local key = "SquidEye.spec"
if 1 == 0 then _G.FPP[key] = {} end
local parts = _G.FPP[key]
if parts == nil or #parts ~= 1 then return "SquidEye.spec: piece 1 out of order (have " .. tostring(parts and #parts) .. ")" end
local piece = [==[			t.expect(most :: number).toBeLessThan(0.2)
			t.expect(lowest).toBeLessThan(WET - 0.01) -- under ...
			t.expect(lowest).toBeGreaterThan(WET - 0.1) -- ... a little
			t.expect(height).toBeCloseTo(WET, 0.01) -- and back
		end)
	end)

	t.describe("the swim's field of view", function()
		t.it("holds across a gap for FovHold and is dropped for the kid", function()
			if not partOn() then
				return
			end
			local state = FirstPerson.new()
			t.expect(FirstPerson.swimKick(state, DT, "Submerged", 5)).toBe(5)
			local clock = 0
			while clock < SQUID.FovHold - 2 * DT do
				clock += DT
				t.expect(FirstPerson.swimKick(state, DT, "Squid", 0)).toBe(5) -- the gap: still the swim's view
			end
			for _ = 1, 4 do
				FirstPerson.swimKick(state, DT, "Squid", 0)
			end
			t.expect(FirstPerson.swimKick(state, DT, "Squid", 0)).toBe(0) -- really out of the ink
			t.expect(FirstPerson.swimKick(state, DT, "Submerged", 3)).toBe(3)
			t.expect(FirstPerson.swimKick(state, DT, "Kid", 0)).toBe(0) -- standing up ends it at once
			t.expect(FirstPerson.swimKick(state, DT, "Squid", 0)).toBe(0)
			t.expect(FirstPerson.swimKick(state, DT, "Squid", 2)).toBe(2) -- the rig's own kick always passes
		end)
	end)

	t.describe("wiring", function()
		t.it("CameraController steps the eye's height and holds the swim's view in first person", function()
			local source = readSource(CameraFolder)
			if source == nil then
				return -- Source is readable in Edit-mode runs only
			end
			t.expect(string.find(source, "cast, FirstPerson.stepHeight(firstPerson, dt, profile))", 1, true)).never.toBeNil()
			t.expect(string.find(source, "local autoKick = if firstPerson.Blend > 0 then FirstPerson.swimKick(firstPerson, dt, profile, output.AutoKick) else output.AutoKick", 1, true)).never.toBeNil()
			t.expect(string.find(source, "fovKick = MathUtil.damp(fovKick, autoKick + widen, FOV.KickSmoothing, dt)", 1, true)).never.toBeNil()
			t.expect(SQUID.RiseOmega).toBeLessThan(SQUID.DiveOmega) -- up slower than down
		end)
	end)
end
]==]
if #piece ~= 2015 or sum(piece) ~= 1419543549 then return "SquidEye.spec: piece 1 MISMATCH " .. #piece .. " " .. sum(piece) end
table.insert(parts, piece)
local src = table.concat(parts)
if #src ~= 8975 or sum(src) ~= 3043667880 then return "SquidEye.spec: WHOLE mismatch " .. #src .. " " .. sum(src) end
local fn, problem = loadstring(src)
if not fn then return "SquidEye.spec: compile error: " .. tostring(problem) end
local parent = game.ServerStorage.Tests.InputCamera
local existing = parent:FindFirstChild("SquidEye.spec")
if existing ~= nil then
	if not existing:IsA("ModuleScript") then return "SquidEye.spec: a " .. existing.ClassName .. " is in the way" end
	game:GetService("ScriptEditorService"):UpdateSourceAsync(existing, function() return src end)
else
	existing = Instance.new("ModuleScript")
	existing.Name = "SquidEye.spec"
	existing.Source = src
	existing.Parent = parent
end
_G.FPP[key] = nil
return "SquidEye.spec: written " .. #existing.Source .. " " .. sum(existing.Source)
