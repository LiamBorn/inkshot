# Re-applies the particle-slot changes to a fresh FxUnits.spec (every anchor must match once).
# usage: python3 -I apply_fxunits_spec.py <in.lua> <out.lua>
import sys
src = open(sys.argv[1], encoding="utf-8").read()
EDITS = []

# 1. header
EDITS.append((
"""-- FX building blocks on DETACHED instances (nothing is parented into the place): colour-banked
-- particle emitters (bounded pool, LRU eviction, freeze) and the screen effects' envelopes.
""",
"""-- FX building blocks on DETACHED instances (nothing is parented into the place): colour-banked
-- particle emitters (bounded pool, LRU eviction, freeze; since 2026-10-08 a slot per spot per frame,
-- because Emit places particles where the emitter is when the frame draws) and the screen effects'
-- envelopes.
"""))

# 2. first test: emitters are reused across frames; one frame's lines at one spot share a slot
EDITS.append((
"""		t.it("one bank per ink colour, one emitter per style, reused across emissions", function()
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
""",
"""		t.it("one bank per ink colour, one emitter per style, reused across frames", function()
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
"""))

# 3. new slot tests, after the tint test
EDITS.append((
"""			t.expect(droplet.Enabled).toBe(false)
			t.expect(droplet.LockedToPart).toBe(false)
			anchor:Destroy()
		end)
""",
"""			t.expect(droplet.Enabled).toBe(false)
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
"""))

# 4. eviction test: each emission in its own frame, slot names
EDITS.append((
"""			particles:Emit("Droplet", Vector3.zero, Vector3.yAxis, RED, 1, { 1, 2 }, 0)
			now = 1
			particles:Emit("Droplet", Vector3.zero, Vector3.yAxis, BLUE, 1, { 1, 2 }, 0)
			now = 2
			particles:Emit("Droplet", Vector3.zero, Vector3.yAxis, RED, 1, { 1, 2 }, 0) -- red is fresh again
			now = 3
			particles:Emit("Droplet", Vector3.zero, Vector3.yAxis, GREEN, 1, { 1, 2 }, 0)
""",
"""			particles:Emit("Droplet", Vector3.zero, Vector3.yAxis, RED, 1, { 1, 2 }, 0)
			now = 1
			particles:Step()
			particles:Emit("Droplet", Vector3.zero, Vector3.yAxis, BLUE, 1, { 1, 2 }, 0)
			now = 2
			particles:Step()
			particles:Emit("Droplet", Vector3.zero, Vector3.yAxis, RED, 1, { 1, 2 }, 0) -- red is fresh again
			now = 3
			particles:Step()
			particles:Emit("Droplet", Vector3.zero, Vector3.yAxis, GREEN, 1, { 1, 2 }, 0)
"""))
EDITS.append((
"""			t.expect(names).toEqual({ "Bank_230_40_90", "Bank_90_220_60" }) -- blue was evicted
""",
"""			t.expect(names).toEqual({ "Bank_230_40_90#1", "Bank_90_220_60#1" }) -- blue was evicted
"""))

# 5. pooling: bounded across frames, capped within one
EDITS.append((
"""		t.it("instances stay bounded however many effects play (pooling)", function()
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
""",
"""		t.it("instances stay bounded however many effects play (pooling)", function()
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
"""))

for old, new in EDITS:
    n = src.count(old)
    if n != 1:
        sys.exit("anchor matched %d times: %r" % (n, old[:100]))
    src = src.replace(old, new)
open(sys.argv[2], "w", encoding="utf-8", newline="").write(src)
print("ok")
