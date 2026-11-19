	t.describe("ShotVfx squid mode (2026-10-08)", function()
		t.it("has the squid sets: the pack's swirl ring in a pale sheen of the paint, and bubble rings", function()
			t.expect(CFG.Sets.DiveRipple[1]).toBe("SwirlSheen")
			t.expect(CFG.Sets.Bubbles[1]).toBe("InkBubbles")
			local sheen, swirl = CFG.Emitters.SwirlSheen, CFG.Emitters.SwirlFlat
			-- the pack's swirl ring, verbatim apart from the sheen
			t.expect(sheen.Texture).toBe(swirl.Texture)
			t.expect(sheen.Lifetime[1]).toBe(swirl.Lifetime[1])
			for index, point in swirl.Size do
				t.expect(sheen.Size[index][2]).toBe(point[2])
			end
			for index, point in swirl.Transparency do
				t.expect(sheen.Transparency[index][2]).toBe(point[2])
			end
			t.expect(sheen.Orientation).toBe("VelocityPerpendicular")
			t.expect(CFG.Emitters.InkBubbles.Texture).toBe(swirl.Texture)
			local h = new()
			t.expect(h.Vfx:PlaySet(Vector3.zero, Vector3.yAxis, INK, "DiveRipple", 0.62)).toBe(true)
			t.expect(h.Vfx:PlaySet(Vector3.zero, Vector3.yAxis, INK, "JumpRipple", 0.62)).toBe(true)
			local ring: ParticleEmitter? = nil
			local plain: ParticleEmitter? = nil
			for _, slot in slots(h) do
				local emitters = emitterNames(slot)
				ring = ring or emitters.SwirlSheen
				plain = plain or emitters.SwirlFlat
			end
			local tint = ShotVfx.paintTint(INK)
			local pale = (ring :: ParticleEmitter).Color.Keypoints[1].Value
			local want = tint:Lerp(Color3.new(1, 1, 1), sheen.Sheen :: number)
			t.expect(pale.R).toBeCloseTo(want.R, 1e-3)
			t.expect(pale.G).toBeCloseTo(want.G, 1e-3)
			t.expect(pale.B).toBeCloseTo(want.B, 1e-3)
			t.expect(pale.B).toBeGreaterThan(tint.B) -- paler than the paint
			-- emitters without a sheen keep the paint tint
			t.expect((plain :: ParticleEmitter).Color.Keypoints[1].Value.G).toBeCloseTo(tint.G, 1e-3)
			h.Vfx:Destroy()
		end)

		t.it("globs that land burst out of a floor or a wall and end where they fall back into it", function()
			local h = new()
			t.expect(h.Vfx:Globs(Vector3.zero, Vector3.yAxis, INK, 12, 1.3, { 10, 16 }, 50, true)).toBe(12)
			local rose = false
			for _ = 1, 40 do
				step(h)
				for _, cframe in h.CFrames do
					t.expect(cframe.Position.Y).toBeGreaterThan(-0.3) -- never under the floor they came out of
					rose = rose or cframe.Position.Y > 0.3
				end
			end
			t.expect(rose).toBe(true)
			t.expect(h.Vfx:GetStats().Blobs).toBe(0)
			-- a wall swimmer's: out of the wall (normal +X), never behind it
			t.expect(h.Vfx:Globs(Vector3.new(5, 4, 0), Vector3.xAxis, INK, 12, 1.3, { 8, 15 }, 70, true)).toBe(12)
			for _ = 1, 40 do
				step(h)
				for _, cframe in h.CFrames do
					t.expect(cframe.Position.X).toBeGreaterThan(4.7)
				end
			end
			h.Vfx:Destroy()
		end)
	end)

