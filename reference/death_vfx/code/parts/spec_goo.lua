	t.describe("ShotVfx goo bursts (death goo, 2026-10-09)", function()
		local GOO = CFG.GooBursts.Death
		local ALT = Color3.fromHex("#2f5bff")

		-- The rendered goo bits (not parked under the map): their positions and round sizes.
		local function gooBits(h: Harness): { { Position: Vector3, Size: number, Color: Color3 } }
			local list = {}
			for index, part in h.Parts do
				local cframe = h.CFrames[index]
				if part.Name == "InkBit" and cframe.Position.Y > -1000 then
					local mesh = part:FindFirstChildOfClass("SpecialMesh") :: SpecialMesh
					table.insert(list, { Position = cframe.Position, Size = mesh.Scale.X, Color = part.Color })
				end
			end
			return list
		end

		t.it("has the death preset, its goo trail and drip style, and tiers that only grow", function()
			t.expect(GOO).never.toBeNil()
			t.expect((CFG.Trails :: any)[GOO.Trail]).never.toBeNil()
			t.expect((CFG.DripStyles :: any)[GOO.Drip]).never.toBeNil()
			t.expect(GOO.BeadSpeed[1] < GOO.BeadSpeed[2]).toBe(true)
			t.expect(GOO.BeadSize[1] > GOO.BeadSize[2]).toBe(true) -- big next to the head, small near the body
			local low, medium, high = CFG.Quality.Low.Goo, CFG.Quality.Medium.Goo, CFG.Quality.High.Goo
			for _, key in { "StrandScale", "BeadScale", "MaxLive", "MaxBursts" } do
				t.expect((medium :: any)[key] >= (low :: any)[key]).toBe(true)
				t.expect((high :: any)[key] >= (medium :: any)[key]).toBe(true)
			end
		end)

		t.it("spreads strings evenly over the cap around the surface and turns them off the camera's way", function()
			local up = Vector3.yAxis
			local cosCone = math.cos(math.rad(GOO.Cone))
			for index = 1, 12 do
				local direction = ShotVfx.gooDirection(up, GOO.Cone, index, 12, 0.7)
				t.expect(direction.Magnitude).toBeCloseTo(1, 1e-4)
				t.expect(direction:Dot(up) >= cosCone - 1e-4).toBe(true)
			end
			-- no axis: the whole sphere (some go down)
			local lowest = 1
			for index = 1, 12 do
				lowest = math.min(lowest, ShotVfx.gooDirection(nil, GOO.Cone, index, 12, 0).Y)
			end
			t.expect(lowest).toBeLessThan(-0.5)
			local toward = Vector3.new(0, 0, 1)
			local turned = ShotVfx.awayFrom(Vector3.new(0.1, 0, 1).Unit, toward, 35)
			t.expect(turned:Dot(toward)).toBeCloseTo(math.cos(math.rad(35)), 1e-3)
			local clear = Vector3.new(1, 0, 0)
			t.expect(ShotVfx.awayFrom(clear, toward, 35)).toBe(clear)
		end)

		t.it("bursts strings of beads that stretch out behind their heads, slow, hang and go", function()
			local h = new()
			t.expect(h.Vfx:GooBurst(Vector3.new(0, 3, 0), Vector3.yAxis, INK, nil, "Death")).toBe(GOO.Strands)
			t.expect(h.Vfx:GetStats().Goo).toBe(GOO.Strands * (GOO.Beads + 1))
			step(h, 15) -- 0.25 s
			local bits = gooBits(h)
			table.sort(bits, function(a, b)
				return (a.Position - Vector3.new(0, 3, 0)).Magnitude > (b.Position - Vector3.new(0, 3, 0)).Magnitude
			end)
			local farSize, nearSize = 0, 0
			for index = 1, GOO.Strands do
				farSize += bits[index].Size
				nearSize += bits[#bits + 1 - index].Size
			end
			t.expect(farSize).toBeGreaterThan(nearSize) -- the heads (big) lead, the small beads trail near the body
			local reachEarly = (bits[1].Position - Vector3.new(0, 3, 0)).Magnitude
			step(h, 21) -- 0.6 s
			local later = gooBits(h)
			local reachLate = 0
			for _, bit in later do
				reachLate = math.max(reachLate, (bit.Position - Vector3.new(0, 3, 0)).Magnitude)
			end
			t.expect(reachLate).toBeGreaterThan(reachEarly)
			t.expect(reachLate).toBeLessThan(reachEarly * 1.8) -- drag: without it 2.4x as far
			step(h, 40) -- 1.25 s
			t.expect(h.Vfx:GetStats().Goo).toBe(0)
			t.expect(h.Vfx:GetStats().Carried).toBe(0) -- every head's trail was dropped
			h.Vfx:Destroy()
		end)

		t.it("trails ride the heads and drip goo on High; Low draws fewer, shorter strings without either", function()
			local h = new()
			local before = h.Vfx:GetStats().DripsSpawned
			h.Vfx:GooBurst(Vector3.new(0, 3, 0), Vector3.yAxis, INK, nil, "Death")
			step(h, 1)
			t.expect(h.Vfx:GetStats().Carried).toBe(GOO.Strands)
			step(h, 20)
			t.expect(h.Vfx:GetStats().DripsSpawned).toBeGreaterThan(before)
			h.Vfx:Destroy()
			local low = new({ Tier = "Low" })
			local tier = CFG.Quality.Low.Goo
			local strands = math.max(1, math.floor(GOO.Strands * tier.StrandScale + 0.5))
			local beads = math.floor(GOO.Beads * tier.BeadScale + 0.5)
			t.expect(low.Vfx:GooBurst(Vector3.new(0, 3, 0), Vector3.yAxis, INK, nil, "Death")).toBe(strands)
			t.expect(low.Vfx:GetStats().Goo).toBe(strands * (beads + 1))
			step(low, 1)
			t.expect(low.Vfx:GetStats().Carried).toBe(0)
			low.Vfx:Destroy()
		end)

		t.it("draws a third of the strings in the second ink, ends them on the floor or back in a wall", function()
			-- Medium: no goo drips (they'd count as bits in the head's ink)
			local h = new({
				Tier = "Medium",
				Ground = function(origin: Vector3, displacement: Vector3): Vector3?
					return if origin.Y > 0 and origin.Y + displacement.Y < 0 then Vector3.new(origin.X, 0, origin.Z) else nil
				end,
			})
			local tier = CFG.Quality.Medium.Goo
			local strands = math.max(1, math.floor(GOO.Strands * tier.StrandScale + 0.5))
			local beads = math.floor(GOO.Beads * tier.BeadScale + 0.5)
			t.expect(h.Vfx:GooBurst(Vector3.new(0, 3, 0), Vector3.yAxis, INK, ALT, "Death")).toBe(strands)
			local altBits = 0
			step(h, 1)
			for _, bit in gooBits(h) do
				if bit.Color == ALT then
					altBits += 1
				end
			end
			local altEvery = math.floor(1 / GOO.AltShare + 0.5)
			t.expect(altBits).toBe(math.floor(strands / altEvery) * (beads + 1))
			for _ = 1, 60 do
				step(h)
				for _, bit in gooBits(h) do
					t.expect(bit.Position.Y).toBeGreaterThan(-0.05) -- nothing under the floor
				end
			end
			h.Vfx:Clear()
			h.Vfx:GooBurst(Vector3.new(5, 4, 0), Vector3.xAxis, INK, nil, "Death")
			for _ = 1, 40 do
				step(h)
				for _, bit in gooBits(h) do
					t.expect(bit.Position.X).toBeGreaterThan(4.9) -- out of the wall, never behind it
				end
			end
			h.Vfx:Destroy()
		end)

		t.it("thins far or crowded bursts, draws none past its range, and keeps the victim's lens clear", function()
			local cameraAt = Vector3.new(0, 3, 100)
			local h = new({
				Camera = function(): Vector3?
					return cameraAt
				end,
			})
			local half = math.max(1, math.floor(GOO.Strands * GOO.Lod.ThinShare + 0.5))
			t.expect(h.Vfx:GooBurst(Vector3.new(0, 3, 0), Vector3.yAxis, INK, nil, "Death")).toBe(half)
			step(h, 1)
			t.expect(h.Vfx:GetStats().Carried).toBe(0) -- thin: no trails
			t.expect(h.Vfx:GooBurst(Vector3.new(0, 3, -200), Vector3.yAxis, INK, nil, "Death")).toBe(0)
			-- (the far, thin burst still showing doesn't count toward MaxBursts: only full ones do)
			cameraAt = Vector3.new(0, 3, 12)
			for _ = 1, CFG.Quality.High.Goo.MaxBursts do
				t.expect(h.Vfx:GooBurst(Vector3.new(0, 3, 0), Vector3.yAxis, INK, nil, "Death")).toBe(GOO.Strands)
			end
			t.expect(h.Vfx:GooBurst(Vector3.new(0, 3, 0), Vector3.yAxis, INK, nil, "Death")).toBe(half)
			h.Vfx:Destroy()
			-- the victim's own view: no string flies at the camera, nothing is drawn right at the lens (Medium: no goo
			-- drips, which fall without being turned)
			local lens = new({
				Tier = "Medium",
				Camera = function(): Vector3?
					return cameraAt
				end,
			})
			lens.Vfx:GooBurst(Vector3.new(0, 3, 0), Vector3.yAxis, INK, nil, "Death", 1, true)
			local toCamera = (cameraAt - Vector3.new(0, 3, 0)).Unit
			for frame = 1, 30 do
				step(lens)
				for _, bit in gooBits(lens) do
					local offset = bit.Position - Vector3.new(0, 3, 0)
					if frame <= 10 and offset.Magnitude > 2 then
						-- turned off the camera's way (the beads' jitter and the first droop allowed)
						t.expect(offset.Unit:Dot(toCamera)).toBeLessThan(math.cos(math.rad(GOO.CameraSafe.Angle - 15)))
					end
					t.expect((bit.Position - cameraAt).Magnitude >= GOO.CameraSafe.Near).toBe(true)
				end
			end
			lens.Vfx:Clear()
			t.expect(lens.Vfx:GetStats().Goo).toBe(0)
			lens.Vfx:Destroy()
		end)
	end)

