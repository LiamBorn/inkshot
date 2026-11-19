	t.describe("ShotVfx paint match (2026-10-09)", function()
		local function toLinear(v: number): number
			return if v <= 0.04045 then v / 12.92 else ((v + 0.055) / 1.055) ^ 2.4
		end

		t.it("tints every team ink so that tint x Scale = Gain x ink + Lift in linear light", function()
			local paint = CFG.PaintLook
			for _, hex in { "ff8a14", "2f5bff", "ff3f9e", "18d48c", "f2e312", "8a3cff", "10d2e6", "ff4150", "a6f01a", "e02cd8" } do
				local ink = Color3.fromHex(hex)
				local tint = ShotVfx.paintTint(ink)
				local inkChannels = { ink.R, ink.G, ink.B }
				local tintChannels = { tint.R, tint.G, tint.B }
				for index = 1, 3 do
					t.expect(tintChannels[index] <= 1 and tintChannels[index] >= 0).toBe(true)
					local want = toLinear(inkChannels[index]) * paint.Gain[index] + paint.Lift[index]
					t.expect(toLinear(tintChannels[index]) * paint.Scale).toBeCloseTo(want, 1e-3)
				end
			end
			-- the sky lifts blue most, so a blue ink's paint is bluer than the ink, never whiter
			local blue = ShotVfx.paintTint(Color3.fromHex("2f5bff"))
			t.expect(blue.B).toBeGreaterThan(blue.G)
			t.expect(blue.G).toBeGreaterThan(blue.R)
		end)

		t.it("draws particles, round trails and ribbons in the paint tint, unlit, at Brightness x Scale", function()
			local h = new()
			h.Vfx:Impact(Vector3.zero, Vector3.yAxis, INK, 3.4, false)
			local splat = emitterNames(slots(h)[1]).SplatFlat
			t.expect(splat.Brightness).toBeCloseTo(CFG.Emitters.SplatFlat.Brightness * CFG.PaintLook.Scale, 1e-4)
			local tint = ShotVfx.paintTint(INK)
			local first = splat.Color.Keypoints[1].Value
			t.expect(first.R).toBeCloseTo(tint.R, 1e-3)
			t.expect(first.G).toBeCloseTo(tint.G, 1e-3)
			t.expect(first.B).toBeCloseTo(tint.B, 1e-3)
			local part = roundPart(h)
			h.Vfx:PrepareRound(part, 0.6, INK)
			local trail = part:FindFirstChild("InkTrail") :: Trail
			t.expect(trail.Brightness).toBeCloseTo(CFG.Trail.Brightness * CFG.PaintLook.Scale, 1e-4)
			t.expect(trail.LightInfluence).toBe(0)
			t.expect(trail.LightEmission).toBe(0)
			t.expect(trail.Color.Keypoints[1].Value.G).toBeCloseTo(tint.G, 1e-3)
			h.Vfx:Beam(Vector3.zero, Vector3.new(0, 0, -20), INK, 0.3)
			local ribbon: Beam? = nil
			for _, d in h.Holder:GetDescendants() do
				if d:IsA("Beam") and d.Name == "InkBeam" then
					ribbon = d
				end
			end
			t.expect((ribbon :: Beam).Brightness).toBeCloseTo(CFG.Beam.Brightness * CFG.PaintLook.Scale, 1e-4)
			t.expect((ribbon :: Beam).LightInfluence).toBe(0)
			h.Vfx:Destroy()
		end)
	end)

