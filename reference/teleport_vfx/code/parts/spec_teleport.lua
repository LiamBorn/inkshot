	t.describe("ShotVfx super jump (teleport)", function()
		t.it("has every Super Jump preset it names", function()
			local jump = CFG.SuperJump
			t.expect((CFG.Trails :: any)[jump.Trail]).never.toBeNil()
			t.expect((CFG.Trails :: any)[jump.SelfTrail]).never.toBeNil()
			t.expect(CFG.Trails.SuperJumpSelf.Width).toBeLessThan(CFG.Trails.SuperJump.Width)
			t.expect((CFG.Fields :: any)[jump.Field]).never.toBeNil()
			t.expect(CFG.DripStyles.JumpGoo).never.toBeNil()
			t.expect(jump.LandSize >= CFG.Impact.BigSize).toBe(true)
			for _, field in CFG.Fields :: { [string]: any } do
				for _, entry in field.Emitters do
					t.expect((CFG.Emitters :: any)[entry.Name]).never.toBeNil()
					t.expect(entry.Rate > 0).toBe(true)
				end
				for _, beam in field.Column.Beams do
					validPoints(t, beam.Transparency, "Column.Transparency")
				end
			end
			t.expect(CFG.Emitters.SwirlFlat.Orientation).toBe("VelocityPerpendicular") -- lies on the ground
			t.expect(CFG.Emitters.SwirlFlat.Texture).toBe(CFG.Emitters.Swirl.Texture)
		end)

		t.it("plays any set at a spot, +Y along the direction, within its range", function()
			local h = new({
				Camera = function(): Vector3?
					return Vector3.zero
				end,
			})
			local down = Vector3.new(0, -1, 0)
			t.expect(h.Vfx:PlaySet(Vector3.new(0, 30, 0), down, INK, "JumpTrail", 1, 400)).toBe(true)
			local list = slots(h)
			t.expect(#list).toBe(1)
			t.expect(emitterNames(list[1]).TrailDrops).never.toBeNil()
			t.expect(list[1].WorldCFrame.UpVector:Dot(down)).toBeCloseTo(1, 1e-5)
			-- the ripple: the flat swirl in the bank nearest its scale
			h.Vfx:PlaySet(Vector3.zero, Vector3.yAxis, INK, "JumpRipple", CFG.SuperJump.RippleScale)
			local ripple: ParticleEmitter? = nil
			for _, slot in slots(h) do
				ripple = ripple or emitterNames(slot).SwirlFlat
			end
			t.expect(ripple).never.toBeNil()
			local _, bucket = ShotVfx.bucketFor(CFG.SuperJump.RippleScale)
			local keypoints = (ripple :: ParticleEmitter).Size.Keypoints
			t.expect(keypoints[#keypoints].Value).toBeCloseTo(5.32519 * bucket, 1e-3)
			-- past the tier's distance only with a longer range
			local far = Vector3.new(0, 0, CFG.Quality.High.MaxDistance + 50)
			t.expect(h.Vfx:PlaySet(far, Vector3.yAxis, INK, "JumpRipple", 1)).toBe(false)
			t.expect(h.Vfx:PlaySet(far, Vector3.yAxis, INK, "JumpRipple", 1, CFG.SuperJump.Range)).toBe(true)
			t.expect(h.Vfx:PlaySet(Vector3.zero, Vector3.yAxis, INK, "NoSuchSet")).toBe(false)
			h.Vfx:Destroy()
		end)

		t.it("raises an ink column with rising drops while a field is refreshed, then fades and pools it", function()
			local h = new()
			local look = CFG.Fields.JumpMarker
			h.Vfx:Field("jumpmarker:7", Vector3.new(10, 2, 0), 6.4, INK, "JumpMarker")
			t.expect(h.Vfx:GetStats().Fields).toBe(1)
			local found: BasePart? = nil
			for _, d in h.Holder:GetDescendants() do
				if d:IsA("BasePart") and d.Name == "InkField" then
					found = d
				end
			end
			t.expect(found).never.toBeNil()
			local part = found :: BasePart
			t.expect(part.Position).toBe(Vector3.new(10, 2, 0))
			local emitters: { ParticleEmitter } = {}
			local beams: { Beam } = {}
			local points = 0
			for _, d in part:GetDescendants() do
				if d:IsA("ParticleEmitter") then
					table.insert(emitters, d)
				elseif d:IsA("Beam") then
					table.insert(beams, d)
				elseif d:IsA("Attachment") and string.sub(d.Name, 1, 10) == "FieldPoint" then
					points += 1
				end
			end
			t.expect(points).toBe(look.Points + 1)
			t.expect(#emitters).toBe((look.Points + 1) * #look.Emitters)
			t.expect(#beams).toBe(#look.Column.Beams)
			for _, emitter in emitters do
				t.expect(emitter.Enabled).toBe(true)
				t.expect(emitter.LockedToPart).toBe(false)
			end
			t.expect((part:FindFirstChild("FieldPoint0") :: Attachment):FindFirstChild("RiseDrops")).never.toBeNil()
			t.expect(((part:FindFirstChild("FieldPoint0") :: Attachment):FindFirstChild("RiseDrops") :: ParticleEmitter).Rate)
				.toBeCloseTo(look.Emitters[1].Rate * CFG.Quality.High.CountScale, 1e-4)
			t.expect((part:FindFirstChild("FieldPoint1") :: Attachment).Position.Magnitude).toBeCloseTo(6.4 * look.RingAt, 1e-4)
			for _, beam in beams do
				t.expect(beam.Enabled).toBe(true)
				t.expect(beam.FaceCamera).toBe(true)
			end
			-- refreshed every frame it stays, following its spot
			step(h)
			h.Vfx:Field("jumpmarker:7", Vector3.new(12, 2, 0), 6.4, INK, "JumpMarker")
			step(h)
			t.expect(h.Vfx:GetStats().Fields).toBe(1)
			t.expect(part.Position).toBe(Vector3.new(12, 2, 0))
			-- not refreshed: it stops emitting, the column fades, then the part pools
			step(h)
			t.expect(h.Vfx:GetStats().Fields).toBe(0)
			t.expect(emitters[1].Enabled).toBe(false)
			t.expect(beams[1].Enabled).toBe(true) -- fading
			step(h, math.ceil((look.Column.FadeTime + 0.02) / DT))
			t.expect(beams[1].Enabled).toBe(false)
			step(h, math.ceil(1.2 / DT))
			t.expect(part.Position.Y).toBeLessThan(-1000)
			-- the next field reuses it
			h.Vfx:Field("jumpmarker:8", Vector3.new(0, 2, 0), 6.4, INK, "JumpMarker")
			t.expect(part.Position).toBe(Vector3.new(0, 2, 0))
			t.expect(emitters[1].Enabled).toBe(true)
			h.Vfx:Clear()
			t.expect(h.Vfx:GetStats().Fields).toBe(0)
			t.expect(part.Position.Y).toBeLessThan(-1000)
			h.Vfx:Destroy()
			t.expect(part.Parent).toBeNil()
		end)

		t.it("drips goo off a super jumper in its own style", function()
			local h = new()
			local style = CFG.DripStyles.JumpGoo
			local width = CFG.SuperJump.GooWidth
			t.expect(h.Vfx:Drip(Vector3.new(0, 40, 0), Vector3.new(100, 0, 0), INK, width, "JumpGoo")).toBe(true)
			step(h)
			t.expect(#h.CFrames).toBe(1)
			-- it keeps Carry of the jumper's velocity (+- the jitter)
			t.expect(h.CFrames[1].Position.X).toBeCloseTo(100 * style.Carry * DT, style.Jitter * DT + 1e-3)
			local bit: SpecialMesh? = nil
			for _, d in h.Holder:GetDescendants() do
				if d:IsA("SpecialMesh") and d.Parent ~= nil and d.Parent.Name == "InkBit" then
					bit = d
				end
			end
			local size = (bit :: SpecialMesh).Scale.X
			t.expect(size >= style.Size[1] * width - 1e-4 and size <= style.Size[2] * width + 1e-4).toBe(true)
			-- it hangs longer than a round's drip
			step(h, math.ceil((CFG.Drip.Life[2] + 0.05) / DT))
			t.expect(h.Vfx:GetStats().Drips).toBe(1)
			step(h, math.ceil(style.Life[2] / DT))
			t.expect(h.Vfx:GetStats().Drips).toBe(0)
			-- an unknown style is a round's drip
			t.expect(h.Vfx:Drip(Vector3.new(0, 40, 0), Vector3.zero, INK, 0.7, "NoSuchStyle")).toBe(true)
			h.Vfx:Destroy()
		end)
	end)

