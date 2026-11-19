--!strict
-- FX building blocks on DETACHED instances (nothing is parented into the place): colour-banked
-- particle emitters (bounded pool, LRU eviction, freeze) and the screen effects' envelopes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local FXConfig = require(ReplicatedStorage.Shared.Config.FXConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Particles = require(Controllers.FXController.Particles)
local ScreenFx = require(Controllers.FXController.ScreenFx)

local RED = Color3.fromRGB(230, 40, 90)
local BLUE = Color3.fromRGB(40, 120, 240)
local GREEN = Color3.fromRGB(90, 220, 60)

local function detachedAnchor(): Part
	local part = Instance.new("Part")
	part.Anchored = true
	return part
end

return function(t: TestKit.Context)
	t.describe("Particles", function()
		t.it("one bank per ink colour, one emitter per style, reused across emissions", function()
			local anchor = detachedAnchor()
			local particles = Particles.new(anchor, 4)
			t.expect(particles:Emit("Droplet", Vector3.zero, Vector3.yAxis, RED, 6, { 8, 16 }, 40)).toBe(true)
			t.expect(particles:Emit("Droplet", Vector3.new(5, 0, 0), Vector3.xAxis, RED, 3, { 8, 16 }, 40)).toBe(true)
			t.expect(particles:Emit("Ring", Vector3.zero, Vector3.yAxis, RED, 1, { 0.02, 0.02 }, 0)).toBe(true)
			t.expect(particles:Emit("Droplet", Vector3.zero, Vector3.yAxis, BLUE, 2, { 8, 16 }, 40)).toBe(true)
			local stats = particles:GetStats()
			t.expect(stats.Banks).toBe(2)
			t.expect(stats.Emitters).toBe(3)
			t.expect(stats.Emitted).toBe(12)
			t.expect(stats.Calls).toBe(4)
			t.expect(#anchor:GetChildren()).toBe(2)
			anchor:Destroy()
		end)

		t.it("tints each emitter with the bank colour (and the style's white mix)", function()
			local anchor = detachedAnchor()
			local particles = Particles.new(anchor, 4)
			particles:Emit("Droplet", Vector3.zero, Vector3.yAxis, RED, 1, { 1, 2 }, 0)
			particles:Emit("Sparkle", Vector3.zero, Vector3.yAxis, RED, 1, { 1, 2 }, 0)
			local bank = anchor:GetChildren()[1]
			local droplet = bank:FindFirstChild("Droplet") :: ParticleEmitter
			local sparkle = bank:FindFirstChild("Sparkle") :: ParticleEmitter
			t.expect(droplet.Color.Keypoints[1].Value).toBe(RED)
			local mixed = RED:Lerp(Color3.new(1, 1, 1), (FXConfig.Styles :: any).Sparkle.WhiteMix)
			t.expect(sparkle.Color.Keypoints[1].Value).toBe(mixed)
			t.expect(droplet.Enabled).toBe(false)
			t.expect(droplet.LockedToPart).toBe(false)
			anchor:Destroy()
		end)

		t.it("evicts the least recently used colour beyond the bank limit", function()
			local anchor = detachedAnchor()
			local now = 0
			local particles = Particles.new(anchor, 2, function()
				return now
			end)
			particles:Emit("Droplet", Vector3.zero, Vector3.yAxis, RED, 1, { 1, 2 }, 0)
			now = 1
			particles:Emit("Droplet", Vector3.zero, Vector3.yAxis, BLUE, 1, { 1, 2 }, 0)
			now = 2
			particles:Emit("Droplet", Vector3.zero, Vector3.yAxis, RED, 1, { 1, 2 }, 0) -- red is fresh again
			now = 3
			particles:Emit("Droplet", Vector3.zero, Vector3.yAxis, GREEN, 1, { 1, 2 }, 0)
			local stats = particles:GetStats()
			t.expect(stats.Banks).toBe(2)
			t.expect(stats.Evicted).toBe(1)
			local names = {}
			for _, child in anchor:GetChildren() do
				table.insert(names, child.Name)
			end
			table.sort(names)
			t.expect(names).toEqual({ "Bank_230_40_90", "Bank_90_220_60" }) -- blue was evicted
			particles:SetMaxBanks(1)
			t.expect(particles:GetStats().Banks).toBe(1)
			anchor:Destroy()
		end)

		t.it("instances stay bounded however many effects play (pooling)", function()
			local anchor = detachedAnchor()
			local particles = Particles.new(anchor, 3)
			local colors = { RED, BLUE, GREEN }
			local rng = Random.new(19)
			for i = 1, 400 do
				local style = if i % 2 == 0 then "Ring" else "Droplet" -- 2 and 3 are coprime: every pair occurs
				particles:Emit(style, Vector3.new(rng:NextNumber() * 50, 0, 0), Vector3.yAxis, colors[(i % 3) + 1], 4, { 5, 9 }, 30)
			end
			t.expect(#anchor:GetDescendants()).toBe(3 + 3 * 2) -- 3 banks x (Droplet + Ring)
			anchor:Destroy()
		end)

		t.it("refuses unknown styles and empty counts; freezes and clears", function()
			local anchor = detachedAnchor()
			local particles = Particles.new(anchor, 2)
			t.expect(particles:Emit("Nope", Vector3.zero, Vector3.yAxis, RED, 3, { 1, 2 }, 0)).toBe(false)
			t.expect(particles:Emit("Droplet", Vector3.zero, Vector3.yAxis, RED, 0, { 1, 2 }, 0)).toBe(false)
			particles:Emit("Droplet", Vector3.zero, Vector3.yAxis, RED, 2, { 1, 2 }, 0)
			particles:SetTimeScale(0)
			local emitter = anchor:GetChildren()[1]:FindFirstChildOfClass("ParticleEmitter") :: ParticleEmitter
			t.expect(emitter.TimeScale).toBe(0)
			particles:Emit("Mist", Vector3.zero, Vector3.yAxis, RED, 1, { 1, 2 }, 0) -- created while frozen
			t.expect((anchor:GetChildren()[1]:FindFirstChild("Mist") :: ParticleEmitter).TimeScale).toBe(0)
			particles:SetTimeScale(1)
			t.expect(emitter.TimeScale).toBe(1)
			particles:Clear()
			t.expect(#anchor:GetChildren()).toBe(0)
			anchor:Destroy()
		end)

		t.it("orients an emission so +Y is the requested direction", function()
			for _, direction in { Vector3.yAxis, -Vector3.yAxis, Vector3.new(1, 1, 0).Unit, Vector3.zAxis } do
				local frame = Particles._orientedAt(Vector3.new(3, 4, 5), direction)
				t.expect(frame.UpVector).toBeCloseTo(direction, 1e-5)
				t.expect(frame.Position).toBe(Vector3.new(3, 4, 5))
			end
			t.expect(Particles._colorKey(Color3.fromRGB(1, 2, 3))).toBe("1_2_3")
		end)
	end)

	t.describe("ScreenFx", function()
		local function newScreen()
			local gui = Instance.new("Folder")
			local host = Instance.new("Folder")
			local screen = ScreenFx.new(gui, function()
				return host
			end)
			return screen, gui, host
		end

		t.it("kill flash rises fast, shows the edge frames in the ink colour, then fades out", function()
			local screen, gui, host = newScreen()
			screen:KillFlash(RED)
			screen:Step(0.02)
			local state = screen:GetState()
			t.expect(state.FlashVisible).toBe(true)
			t.expect(state.Kill).toBeGreaterThan(0.3)
			local frame = (gui:FindFirstChild("InkFxScreen") :: ScreenGui):FindFirstChild("Top") :: Frame
			t.expect(frame.BackgroundColor3).toBe(RED)
			t.expect(frame.BackgroundTransparency).toBeLessThan(1)
			for _ = 1, 60 do
				screen:Step(1 / 60)
			end
			t.expect(screen:GetState().FlashVisible).toBe(false)
			screen:Destroy()
			gui:Destroy()
			host:Destroy()
		end)

		t.it("grade pulses enable the colour correction only while active, in the injected host", function()
			local screen, gui, host = newScreen()
			t.expect(screen:GetState().GradeEnabled).toBe(false)
			screen:HurtPulse(1)
			screen:Step(1 / 60)
			t.expect(screen:GetState().GradeEnabled).toBe(true)
			t.expect(host:FindFirstChild("InkFxGrade")).never.toBeNil()
			for _ = 1, 60 do
				screen:Step(1 / 60)
			end
			t.expect(screen:GetState().GradeEnabled).toBe(false)
			screen:Destroy()
			gui:Destroy()
			host:Destroy()
		end)

		t.it("the swim tint eases in and out", function()
			local screen, gui, host = newScreen()
			screen:SetSwim(true, BLUE)
			for _ = 1, 60 do
				screen:Step(1 / 60)
			end
			local grade = host:FindFirstChild("InkFxGrade") :: ColorCorrectionEffect
			t.expect(screen:GetState().Swim).toBeGreaterThan(0.99)
			t.expect(grade.TintColor).never.toBe(Color3.new(1, 1, 1))
			screen:SetSwim(false)
			for _ = 1, 120 do
				screen:Step(1 / 60)
			end
			t.expect(screen:GetState().Swim).toBe(0)
			t.expect(screen:GetState().GradeEnabled).toBe(false)
			screen:Destroy()
			gui:Destroy()
			host:Destroy()
		end)

		t.it("low quality turns the post effects off; blur pulses decay", function()
			local screen, gui, host = newScreen()
			screen:SetQuality(false, false)
			screen:GoPop()
			screen:BlurPulse(1)
			screen:Step(1 / 60)
			t.expect(screen:GetState().GradeEnabled).toBe(false)
			t.expect(screen:GetState().BlurEnabled).toBe(false)
			screen:SetQuality(true, true)
			screen:BlurPulse(1)
			screen:Step(1 / 60)
			t.expect(screen:GetState().BlurEnabled).toBe(true)
			for _ = 1, 60 do
				screen:Step(1 / 60)
			end
			t.expect(screen:GetState().BlurEnabled).toBe(false)
			screen:Reset()
			t.expect(screen:GetState().Go).toBe(0)
			screen:Destroy()
			t.expect(gui:FindFirstChild("InkFxScreen")).toBeNil()
			gui:Destroy()
			host:Destroy()
		end)
	end)
end
