--!strict
-- Swim speed lines (FXController/SpeedLines, INKWAVE screenfx.js "speed streaks"): the lane pattern,
-- the speed envelope, the radial fade toward the sides and corners, outward motion, the squid-form
-- burst and the pooled labels, all on DETACHED instances with a fixed 1920x1080 viewport.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local FXConfig = require(ReplicatedStorage.Shared.Config.FXConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local SpeedLines = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.FXController.SpeedLines)

local CFG = FXConfig.Screen.SpeedLines
local GREEN = Color3.fromRGB(90, 220, 60)
local W, H = 1920, 1080
local DT = 1 / 60

local function newLines(): (SpeedLines.SpeedLines, Folder)
	local holder = Instance.new("Folder")
	local lines = SpeedLines.new(holder, function(): Vector2
		return Vector2.new(W, H)
	end)
	return lines, holder
end

local function run(lines: SpeedLines.SpeedLines, seconds: number)
	for _ = 1, math.floor(seconds / DT + 0.5) do
		lines:Step(DT)
	end
end

local function shownLabels(holder: Folder): { ImageLabel }
	local list = {}
	for _, d in holder:GetDescendants() do
		if d:IsA("ImageLabel") and d.Visible then
			table.insert(list, d)
		end
	end
	return list
end

return function(t: TestKit.Context)
	t.describe("SpeedLines lanes", function()
		t.it("lights about half of INKWAVE's 96 lanes, spread around the whole screen", function()
			local lanes = SpeedLines.lanes(96)
			t.expect(#lanes).toBeGreaterThan(30)
			t.expect(#lanes).toBeLessThan(66)
			local quadrants = { 0, 0, 0, 0 }
			for _, lane in lanes do
				local q = (if lane.Cos >= 0 then 1 else 2) + (if lane.Sin >= 0 then 0 else 2)
				quadrants[q] += 1
			end
			for _, n in quadrants do
				t.expect(n).toBeGreaterThan(3)
			end
		end)

		t.it("the lane pattern is deterministic and lower tiers keep the line width", function()
			local a, b = SpeedLines.lanes(96), SpeedLines.lanes(96)
			t.expect(#a).toBe(#b)
			t.expect(a[1].Degrees).toBe(b[1].Degrees)
			local low = SpeedLines.lanes(48)
			t.expect(#low).toBeLessThan(#a)
			local sector = 2 * math.pi / CFG.BaseLanes
			for _, lane in low do
				t.expect(lane.HalfWidth).toBeLessThanOrEqual(0.15 * sector * CFG.Width + 1e-9)
			end
		end)
	end)

	t.describe("SpeedLines envelope", function()
		t.it("nothing below 6.5 m/s, the peak at the swim top speed", function()
			t.expect(SpeedLines.target(0)).toBe(0)
			t.expect(SpeedLines.target(CFG.MinSpeed)).toBe(0)
			t.expect(SpeedLines.target((CFG.MinSpeed + CFG.FullSpeed) / 2)).toBeCloseTo(CFG.Peak / 2, 1e-6)
			t.expect(SpeedLines.target(CFG.FullSpeed)).toBeCloseTo(CFG.Peak, 1e-6)
			t.expect(SpeedLines.target(1000)).toBeCloseTo(CFG.Peak, 1e-6)
			t.expect(SpeedLines.target(0 / 0)).toBe(0)
		end)

		t.it("eases in while swimming fast, out after surfacing, and is disabled when idle", function()
			local lines, holder = newLines()
			lines:Step(DT)
			t.expect(lines:GetState().Visible).toBe(false)
			lines:SetMotion(true, CFG.FullSpeed, GREEN)
			run(lines, 0.1)
			local early = lines:GetState().Level
			t.expect(early).toBeGreaterThan(0)
			t.expect(early).toBeLessThan(CFG.Peak)
			run(lines, 1.5)
			local state = lines:GetState()
			t.expect(state.Level).toBeGreaterThan(CFG.Peak * 0.98)
			t.expect(state.Visible).toBe(true)
			t.expect(state.Lines).toBeGreaterThan(8)
			lines:SetMotion(false, CFG.FullSpeed, GREEN)
			run(lines, 3)
			t.expect(lines:GetState().Level).toBe(0)
			t.expect(lines:GetState().Visible).toBe(false)
			t.expect(#shownLabels(holder)).toBe(0)
			lines:Destroy()
			holder:Destroy()
		end)

		t.it("a slow or dry squid draws nothing", function()
			local lines, holder = newLines()
			lines:SetMotion(true, CFG.MinSpeed - 1, GREEN) -- slow swim
			run(lines, 1)
			t.expect(lines:GetState().Visible).toBe(false)
			lines:SetMotion(false, CFG.FullSpeed, GREEN) -- fast but not submerged
			run(lines, 1)
			t.expect(lines:GetState().Visible).toBe(false)
			lines:Destroy()
			holder:Destroy()
		end)

		t.it("turning into a squid gives a short burst that fades on its own", function()
			local lines, holder = newLines()
			lines:SetMotion(false, CFG.EnterBurstSpeed, GREEN) -- running kid
			lines:Burst()
			run(lines, 0.08)
			local state = lines:GetState()
			t.expect(state.Visible).toBe(true)
			t.expect(state.Burst).toBeGreaterThan(CFG.EnterBurst * 0.5)
			t.expect(state.Lines).toBeGreaterThan(0)
			run(lines, CFG.EnterBurstTime + 0.1)
			t.expect(lines:GetState().Burst).toBe(0)
			t.expect(lines:GetState().Visible).toBe(false)
			-- from a standstill the whoosh is half as strong
			lines:SetMotion(false, 0, GREEN)
			lines:Burst()
			run(lines, 0.06)
			t.expect(lines:GetState().Burst).toBeLessThan(CFG.EnterBurst * 0.55)
			lines:Destroy()
			holder:Destroy()
		end)

		t.it("the CameraShake setting scales the lines and 0 turns them off", function()
			local lines, holder = newLines()
			lines:SetMotion(true, CFG.FullSpeed, GREEN)
			run(lines, 1.5)
			local full = lines:GetState().Intensity
			lines:SetScale(0.5)
			lines:Step(DT)
			t.expect(lines:GetState().Intensity).toBeCloseTo(full * 0.5, 0.01)
			lines:SetScale(0)
			lines:Step(DT)
			t.expect(lines:GetState().Visible).toBe(false)
			lines:Destroy()
			holder:Destroy()
		end)
	end)

	t.describe("SpeedLines layout", function()
		t.it("keeps the centre clear and is brightest toward the sides and corners", function()
			local lanes = SpeedLines.lanes(96)
			local out = {}
			local near, nearN, far, farN, corners = 0, 0, 0, 0, 0
			for frame = 0, 59 do
				local n = SpeedLines.layout(lanes, frame * DT, W, H, CFG.Peak, out, 1000)
				for i = 1, n do
					local line = out[i]
					t.expect(line.Radius).toBeGreaterThan(CFG.InnerRadius)
					if line.Radius < 0.6 then
						near += line.Alpha
						nearN += 1
					elseif line.Radius > 0.85 then
						far += line.Alpha
						farN += 1
					end
					local dx, dy = math.abs(line.X - W / 2) / (W / 2), math.abs(line.Y - H / 2) / (H / 2)
					if dx > 0.6 and dy > 0.6 and line.Alpha > 0.5 then
						corners += 1
					end
				end
			end
			t.expect(farN).toBeGreaterThan(0)
			t.expect(nearN).toBeGreaterThan(0)
			t.expect(far / farN).toBeGreaterThan(2 * near / nearN)
			t.expect(corners).toBeGreaterThan(20)
		end)

		t.it("lines point at the screen centre and fly outward", function()
			-- the most horizontal lit lane: it reaches 0.89 screen heights on 16:9, so dashes are on screen
			local lane = SpeedLines.lanes(96)[1]
			for _, candidate in SpeedLines.lanes(96) do
				if math.abs(candidate.Cos) > math.abs(lane.Cos) then
					lane = candidate
				end
			end
			local out = {}
			local n0 = SpeedLines.layout({ lane }, 0.5, W, H, CFG.Peak, out, 10)
			t.expect(n0).toBeGreaterThan(0)
			local line = out[1]
			local angle = math.deg(math.atan2(line.Y - H / 2, line.X - W / 2))
			t.expect(((angle - line.Rotation + 540) % 360) - 180).toBeCloseTo(0, 1e-6)
			local before = {}
			for i = 1, n0 do
				before[i] = out[i].Radius
			end
			local step = 0.01
			local n1 = SpeedLines.layout({ lane }, 0.5 + step, W, H, CFG.Peak, out, 10)
			local moved = lane.V / lane.K * step
			local matched = false
			for i = 1, n1 do
				for _, r in before do
					if math.abs(out[i].Radius - (r + moved)) < 1e-9 then
						matched = true
					end
				end
			end
			t.expect(matched).toBe(true)
		end)

		t.it("draws pooled, tinted labels in a full-bleed gui and reuses them", function()
			local lines, holder = newLines()
			lines:SetMotion(true, CFG.FullSpeed, GREEN)
			run(lines, 1.5)
			local gui = holder:FindFirstChild("InkFxSpeedLines") :: ScreenGui
			t.expect(gui).never.toBeNil()
			t.expect(gui.ScreenInsets).toBe(Enum.ScreenInsets.None)
			t.expect(gui.IgnoreGuiInset).toBe(true)
			t.expect(gui.DisplayOrder).toBe(CFG.DisplayOrder)
			local shown = shownLabels(holder)
			t.expect(#shown).toBe(lines:GetState().Lines)
			t.expect(shown[1].ImageColor3).toBe(GREEN:Lerp(Color3.new(1, 1, 1), CFG.WhiteMix))
			local pool = #gui:GetDescendants()
			run(lines, 1)
			t.expect(#gui:GetDescendants()).toBeLessThanOrEqual(math.max(pool, CFG.MaxLines + 1))
			lines:Force(0)
			lines:Step(DT)
			t.expect(lines:GetState().Visible).toBe(false)
			lines:Force(nil)
			lines:Destroy()
			t.expect(holder:FindFirstChild("InkFxSpeedLines")).toBeNil()
			holder:Destroy()
		end)
	end)
end
