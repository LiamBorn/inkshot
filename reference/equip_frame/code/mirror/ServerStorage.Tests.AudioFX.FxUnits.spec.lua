--!strict
-- FX building blocks on DETACHED instances (nothing is parented into the place): colour-banked
-- particle emitters (bounded pool, LRU eviction, freeze; since 2026-10-08 a slot per spot per frame,
-- because Emit places particles where the emitter is when the frame draws) and the screen effects'
-- envelopes.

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
		t.it("one bank per ink colour, one emitter per style, reused across frames", function()
			local anchor = detachedAnchor()
			local particles = Particles.new(anchor, 4)
			t.expect(particles:Emit("Droplet", Vector3.zero, Vector3.yAxis, RED, 6, { 8, 16 }, 40)).toBe(true)
			t.expect(particles:Emit("Ring", Vector3.zero, Vector3.yAxis, RED, 1, { 0.02, 0.02 }, 0)).toBe(true)
			t.expect(particles:Emit("Droplet", Vector3.zero, Vector3.yAxis, BLUE, 2, { 8, 16 }, 40)).toBe(true)
			particles:Step()
			t.expect(particles:Emit("Droplet", Vector3.new(5, 0, 0), Vector3.xAxis, RED, 3, { 8, 16 }, 40)).toBe(true)
			local stats = particles:GetStats()
			t.expect(stats.Banks).toBe(2)
			t.expect(stats.Slots).toBe(2)
			t.expect(stats.Emitters).toBe(3)
			t.expect(stats.Emitted).toBe(12)
			t.expect(stats.Calls).toBe(4)
			t.expect(stats.Overflow).toBe(0)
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

		-- Emit places particles where the emitter is when the frame draws: one attachment moved between the
		-- emissions of a frame drew all of them on the last spot (reference/particle_slots)
		t.it("gives each same-colour emission of a frame its own attachment at its spot, reused the next frame", function()
			local anchor = detachedAnchor()
			local particles = Particles.new(anchor, 4)
			local spots = { Vector3.new(6, 1, 0), Vector3.new(12, 2, 0), Vector3.new(18, 3, 0) }
			for _, spot in spots do
				t.expect(particles:Emit("Droplet", spot, Vector3.yAxis, RED, 3, { 8, 16 }, 40)).toBe(true)
			end
			local attachments = anchor:GetChildren()
			t.expect(#attachments).toBe(3)
			table.sort(attachments, function(a: Instance, b: Instance)
				return a.Name < b.Name
			end)
			for index, attachment in attachments do
				t.expect(attachment.Name).toBe("Bank_230_40_90#" .. index)
				t.expect((attachment :: Attachment).WorldPosition).toBeCloseTo(spots[index], 1e-5)
				t.expect(attachment:FindFirstChild("Droplet")).never.toBeNil()
			end
			particles:Step()
			local nextSpots = { Vector3.new(0, 1, 6), Vector3.new(0, 2, 12), Vector3.new(0, 3, 18) }
			for _, spot in nextSpots do
				particles:Emit("Droplet", spot, Vector3.yAxis, RED, 3, { 8, 16 }, 40)
			end
			t.expect(#anchor:GetChildren()).toBe(3) -- the same three, moved
			for index, attachment in attachments do
				t.expect(attachment.Parent).toBe(anchor)
				t.expect((attachment :: Attachment).WorldPosition).toBeCloseTo(nextSpots[index], 1e-5)
			end
			local stats = particles:GetStats()
			t.expect(stats.Slots).toBe(3)
			t.expect(stats.Emitters).toBe(3)
			t.expect(stats.Overflow).toBe(0)
			anchor:Destroy()
		end)

		t.it("a recipe's lines at one spot share a slot; the same style twice or another direction takes another", function()
			local anchor = detachedAnchor()
			local particles = Particles.new(anchor, 4)
			particles:Emit("Flash", Vector3.zero, Vector3.yAxis, RED, 1, { 0, 0 }, 0)
			particles:Emit("Droplet", Vector3.zero, Vector3.yAxis, RED, 8, { 16, 34 }, 95)
			t.expect(#anchor:GetChildren()).toBe(1)
			particles:Emit("Droplet", Vector3.zero, Vector3.yAxis, RED, 4, { 2, 4 }, 10)
			particles:Emit("Ring", Vector3.zero, -Vector3.yAxis, RED, 1, { 0.02, 0.02 }, 0)
			t.expect(particles:GetStats().Slots).toBe(3)
			local first = anchor:FindFirstChild("Bank_230_40_90#1") :: Attachment
			local second = anchor:FindFirstChild("Bank_230_40_90#2") :: Attachment
			local third = anchor:FindFirstChild("Bank_230_40_90#3") :: Attachment
			t.expect(first:FindFirstChild("Flash")).never.toBeNil()
			-- each emission keeps its own speed / spread: the second Droplet did not retune the first one
			local droplet = first:FindFirstChild("Droplet") :: ParticleEmitter
			t.expect(droplet.Speed.Min).toBe(16)
			t.expect(droplet.Speed.Max).toBe(34)
			local again = second:FindFirstChild("Droplet") :: ParticleEmitter
			t.expect(again.Speed.Min).toBe(2)
			t.expect(again.SpreadAngle.X).toBe(10)
			t.expect(second.WorldPosition).toBeCloseTo(Vector3.zero, 1e-5)
			t.expect(third.WorldCFrame.UpVector).toBeCloseTo(-Vector3.yAxis, 1e-5)
			t.expect(third:FindFirstChild("Ring")).never.toBeNil()
			-- freezing reaches the emitters of every slot
			particles:SetTimeScale(0)
			for _, child in anchor:GetDescendants() do
				if child:IsA("ParticleEmitter") then
					t.expect((child :: ParticleEmitter).TimeScale).toBe(0)
				end
			end
			anchor:Destroy()
		end)

		t.it("past the slot cap a frame reuses the least recently used slot; evicting a colour drops all its slots", function()
			local anchor = detachedAnchor()
			local now = 0
			local particles = Particles.new(anchor, 2, function()
				return now
			end, 3)
			for index = 1, 5 do
				particles:Emit("Droplet", Vector3.new(index * 4, 0, 0), Vector3.yAxis, RED, 2, { 1, 2 }, 0)
			end
			local stats = particles:GetStats()
			t.expect(stats.Slots).toBe(3)
			t.expect(stats.Overflow).toBe(2)
			-- the 4th and 5th emissions took #1 and #2 (least recently used first)
			local xs = {}
			for index = 1, 3 do
				local attachment = anchor:FindFirstChild("Bank_230_40_90#" .. index) :: Attachment
				table.insert(xs, math.floor(attachment.WorldPosition.X + 0.5))
			end
			t.expect(xs).toEqual({ 16, 20, 12 })
			particles:Step()
			particles:Emit("Droplet", Vector3.new(0, 0, 4), Vector3.yAxis, RED, 2, { 1, 2 }, 0)
			t.expect(particles:GetStats().Overflow).toBe(2) -- a new frame: free slots again
			now = 1
			particles:Emit("Droplet", Vector3.zero, Vector3.yAxis, BLUE, 1, { 1, 2 }, 0)
			particles:SetMaxBanks(1)
			t.expect(#anchor:GetChildren()).toBe(1)
			t.expect(particles:GetStats().Slots).toBe(1)
			t.expect(particles:GetStats().Evicted).toBe(1)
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
			particles:Step()
			particles:Emit("Droplet", Vector3.zero, Vector3.yAxis, BLUE, 1, { 1, 2 }, 0)
			now = 2
			particles:Step()
			particles:Emit("Droplet", Vector3.zero, Vector3.yAxis, RED, 1, { 1, 2 }, 0) -- red is fresh again
			now = 3
			particles:Step()
			particles:Emit("Droplet", Vector3.zero, Vector3.yAxis, GREEN, 1, { 1, 2 }, 0)
			local stats = particles:GetStats()
			t.expect(stats.Banks).toBe(2)
			t.expect(stats.Evicted).toBe(1)
			local names = {}
			for _, child in anchor:GetChildren() do
				table.insert(names, child.Name)
			end
			table.sort(names)
			t.expect(names).toEqual({ "Bank_230_40_90#1", "Bank_90_220_60#1" }) -- blue was evicted
			particles:SetMaxBanks(1)
			t.expect(particles:GetStats().Banks).toBe(1)
			anchor:Destroy()
		end)

		t.it("instances stay bounded however many effects play (pooling)", function()
			local colors = { RED, BLUE, GREEN }
			local rng = Random.new(19)
			local function play(particles: Particles.Particles, effects: number, perFrame: number?)
				for i = 1, effects do
					local style = if i % 2 == 0 then "Ring" else "Droplet" -- 2 and 3 are coprime: every pair occurs
					particles:Emit(style, Vector3.new(rng:NextNumber() * 50, 0, 0), Vector3.yAxis, colors[(i % 3) + 1], 4, { 5, 9 }, 30)
					if perFrame and i % perFrame == 0 then
						particles:Step()
					end
				end
			end
			-- four effects a frame: some colour gets two of them, so each bank keeps two slots
			local anchor = detachedAnchor()
			local particles = Particles.new(anchor, 3)
			play(particles, 400, 4)
			local stats = particles:GetStats()
			t.expect(stats.Slots).toBe(3 * 2)
			t.expect(stats.Emitters <= stats.Slots * 2).toBe(true) -- Droplet + Ring at most
			local count = #anchor:GetDescendants()
			t.expect(count).toBe(stats.Slots + stats.Emitters)
			play(particles, 400, 4)
			t.expect(#anchor:GetDescendants()).toBe(count) -- the same slots and emitters again
			t.expect(particles:GetStats().Overflow).toBe(0)
			anchor:Destroy()
			-- all in one frame: each bank stops at the slot cap (16) and the rest share slots
			local flood = detachedAnchor()
			local burst = Particles.new(flood, 3)
			play(burst, 400)
			local flooded = burst:GetStats()
			t.expect(flooded.Slots).toBe(3 * 16)
			t.expect(flooded.Overflow).toBe(400 - 3 * 16)
			t.expect(#flood:GetDescendants()).toBe(flooded.Slots + flooded.Emitters)
			flood:Destroy()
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
