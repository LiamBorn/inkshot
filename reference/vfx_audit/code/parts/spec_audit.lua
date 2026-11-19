	t.describe("ShotVfx for the rest of the game (VFX audit)", function()
		t.it("throws a spray of ink-mesh globs in a cone (death bursts)", function()
			local h = new()
			t.expect(h.Vfx:Globs(Vector3.new(0, 3, 0), Vector3.yAxis, INK, 6, 1.3, { 10, 20 }, 30)).toBe(6)
			t.expect(h.Vfx:GetStats().Blobs).toBe(6)
			step(h, 2)
			for _, cframe in h.CFrames do
				t.expect(cframe.Position.Y).toBeGreaterThan(3) -- thrown up
			end
			t.expect(h.Vfx:Globs(Vector3.new(0 / 0, 0, 0), Vector3.yAxis, INK, 3)).toBe(0)
			h.Vfx:Destroy()
		end)

		t.it("has the sets the FX recipes play, and ripples as wide as a slam", function()
			for _, name in { "Hit", "Sparks", "Drops", "Glint", "Shimmer", "Wake", "Sputter" } do
				t.expect((CFG.Sets :: any)[name]).never.toBeNil()
			end
			local h = new()
			t.expect(h.Vfx:PlaySet(Vector3.zero, Vector3.yAxis, INK, "JumpRipple", 20.8 * 2 / CFG.Slam.SwirlSpan)).toBe(true)
			local ripple: ParticleEmitter? = nil
			for _, slot in slots(h) do
				ripple = ripple or emitterNames(slot).SwirlFlat
			end
			local keypoints = (ripple :: ParticleEmitter).Size.Keypoints
			t.expect(keypoints[#keypoints].Value).toBeGreaterThan(30) -- ~ the slam's 41.6-stud blast
			-- impacts still stop at the 1.8 bank
			local _, biggest = ShotVfx.bucketFor(ShotVfx.scaleFor(1000))
			t.expect(biggest).toBe(1.8)
			h.Vfx:Destroy()
		end)

		t.it("the slam's shockwave is the swirl ripple and the tempest rains the pack's teardrops", function()
			local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
			local SpecialVisuals = require(Controllers.SubSpecialController.SpecialVisuals) :: any
			local sprays: { { any } } = {}
			local effects = {
				Carry = function() end,
				Drop = function() end,
				Drip = function() end,
				Splat = function() end,
				Ring = function() end,
				Spray = function(...: any)
					table.insert(sprays, table.pack(...))
				end,
			}
			local world = {
				Raycast = function(): any
					return nil
				end,
			}
			local folder = Instance.new("Folder")
			local specials = SpecialVisuals.new(folder, world, effects)
			specials:OnEvent({ Phase = "Impact", Position = Vector3.new(0, 1, 0), Data = { Radius = 20 }, ServerTime = 1000, CombatantId = 1, SpecialId = "TidalSlam" }, INK, 1000)
			t.expect(#sprays).toBe(1)
			t.expect(sprays[1][4]).toBe("JumpRipple")
			t.expect(sprays[1][5]).toBeCloseTo(40 / CFG.Slam.SwirlSpan, 1e-6)
			t.expect(folder:FindFirstChild("SlamShockwave", true)).toBeNil()
			specials:OnEvent({ Phase = "Cloud", Position = Vector3.new(0, 40, -30), Data = { StormId = 3, Direction = Vector3.new(0, 0, -1), Elapsed = 1 }, ServerTime = 1000, CombatantId = 1, SpecialId = "InkTempest" }, INK, 1000)
			local rain = folder:FindFirstChild("RainStreaks", true) :: ParticleEmitter
			t.expect(rain).never.toBeNil()
			t.expect(rain.Texture).toBe(CFG.Emitters.RainDrops.Texture)
			t.expect(rain.Orientation).toBe(Enum.ParticleOrientation.VelocityParallel)
			specials:Destroy()
			-- without Spray the old shockwave ring stays
			local plain = SpecialVisuals.new(folder, world)
			plain:OnEvent({ Phase = "Impact", Position = Vector3.new(0, 1, 0), Data = { Radius = 20 }, ServerTime = 1000, CombatantId = 1, SpecialId = "TidalSlam" }, INK, 1000)
			t.expect(folder:FindFirstChild("SlamShockwave", true)).never.toBeNil()
			plain:Destroy()
			folder:Destroy()
		end)
	end)

