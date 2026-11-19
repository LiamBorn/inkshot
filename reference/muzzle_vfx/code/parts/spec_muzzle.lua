	t.describe("ShotVfx muzzle shot (2026-10-11)", function()
		-- a gun held at `cframe`: its Grip part with the barrel tip (the puppet's Muzzle attachment) 2 studs ahead
		local function gun(h: Harness, cframe: CFrame): (BasePart, Attachment)
			local grip = Instance.new("Part")
			grip.Anchored = true
			grip.CFrame = cframe
			grip.Parent = h.Holder
			local muzzle = Instance.new("Attachment")
			muzzle.Name = "Muzzle"
			muzzle.Position = Vector3.new(0, 0.5, -2)
			muzzle.Parent = grip
			return grip, muzzle
		end
		local function rigs(h: Harness): { BasePart }
			local list = {}
			for _, child in h.Holder:GetChildren() do
				if child:IsA("BasePart") and child.Name == "InkMuzzleRig" then
					table.insert(list, child)
				end
			end
			return list
		end
		local function lastSize(emitter: ParticleEmitter): number
			local points = emitter.Size.Keypoints
			return points[#points].Value
		end
		local FORWARD = Vector3.new(0, 0, -1)

		t.it("has its emitters, drip style and a muzzle-shot entry in every tier", function()
			for _, name in CFG.Sets.MuzzleShot do
				t.expect((CFG.Emitters :: any)[name]).never.toBeNil()
			end
			t.expect(CFG.Emitters.MuzzleFlash.Texture).toBe(SPLAT) -- the impact's splat flipbook
			t.expect(CFG.Emitters.MuzzleSpikes.Texture).toBe(CFG.Emitters.PuddleDrops.Texture) -- its teardrops
			t.expect(CFG.Emitters.MuzzleRing.Texture).toBe(CFG.Emitters.Swirl.Texture) -- the burst's swirl ring
			t.expect((CFG.DripStyles :: any).Muzzle).never.toBeNil()
			local low, medium, high = CFG.Quality.Low.MuzzleShot, CFG.Quality.Medium.MuzzleShot, CFG.Quality.High.MuzzleShot
			for _, tier in { low, medium, high } do
				t.expect(type(tier.Spikes)).toBe("boolean")
				t.expect(type(tier.Ring)).toBe("boolean")
				t.expect(type(tier.Streak)).toBe("boolean")
				t.expect(tier.Dribble >= 0 and tier.Dribble <= 1).toBe(true)
			end
			t.expect(medium.Dribble >= low.Dribble and high.Dribble >= medium.Dribble).toBe(true)
			local longest = 0
			for _, name in CFG.Sets.MuzzleShot do
				longest = math.max(longest, (CFG.Emitters :: any)[name].Lifetime[2])
			end
			t.expect(CFG.MuzzleShot.Hold > longest).toBe(true) -- a rig outlives its particles and streak
			t.expect(CFG.MuzzleShot.Hold > CFG.MuzzleShot.Streak.Life).toBe(true)
		end)

		t.it("plays on the barrel: a rig with the flash, spikes and ring riding the gun, a streak to the shot's path", function()
			local h = new()
			local grip, muzzle = gun(h, CFrame.new(10, 4, 0))
			local origin = Vector3.new(10.2, 4.8, -1) -- the gameplay muzzle, off the visible tip (10, 4.5, -2)
			local emitted = h.Vfx:GetStats().Emitted
			t.expect(h.Vfx:MuzzleShot(muzzle, origin, FORWARD, INK, 1, false)).toBe(true)
			local list = rigs(h)
			t.expect(#list).toBe(1)
			local rig = list[1]
			t.expect((rig.Position - muzzle.WorldPosition).Magnitude).toBeCloseTo(0, 1e-4)
			-- +Y = the ink's way out: forward, bending toward the shot's path (above the tip here)
			local up = rig.CFrame.UpVector
			t.expect(up:Dot(FORWARD) > 0.9).toBe(true)
			t.expect(up.Y > 0).toBe(true)
			local flash = rig:FindFirstChild("Flash") :: Attachment
			local emitters = emitterNames(flash)
			for _, name in CFG.Sets.MuzzleShot do
				t.expect(emitters[name]).never.toBeNil()
				t.expect(emitters[name].LockedToPart).toBe(true)
			end
			local tint = ShotVfx.paintTint(INK)
			local first = emitters.MuzzleFlash.Color.Keypoints[1].Value
			t.expect(first.R).toBeCloseTo(tint.R, 1e-3)
			t.expect(first.G).toBeCloseTo(tint.G, 1e-3)
			t.expect(first.B).toBeCloseTo(tint.B, 1e-3)
			t.expect(lastSize(emitters.MuzzleFlash)).toBeCloseTo(1.1, 1e-4) -- a rifle's flash at scale 1
			t.expect(h.Vfx:GetStats().Emitted - emitted).toBe(1 + CFG.Emitters.MuzzleSpikes.EmitCount + 1)
			local streak = rig:FindFirstChild("InkStreak") :: Beam
			t.expect(streak.Enabled).toBe(true)
			t.expect(streak.Width0).toBeCloseTo(CFG.MuzzleShot.Streak.Width, 1e-4)
			local finish = (streak.Attachment1 :: Attachment).WorldPosition
			-- the streak reaches the shot's line Reach studs past the tip
			local along = origin + FORWARD * ((finish - origin):Dot(FORWARD))
			t.expect((finish - along).Magnitude).toBeCloseTo(0, 1e-3)
			t.expect((muzzle.WorldPosition - finish):Dot(FORWARD)).toBeCloseTo(-CFG.MuzzleShot.Streak.Reach, 1e-3)
			local stats = h.Vfx:GetStats()
			t.expect(stats.MuzzleShots).toBe(1)
			t.expect(stats.MuzzleRigs).toBe(1)
			t.expect(stats.Blobs).toBe(CFG.MuzzleShot.Globs)
			-- the gun moves and turns: the rig rides it, its ink still leaving the barrel the same way
			grip.CFrame = CFrame.new(14, 5, 3) * CFrame.Angles(0, math.rad(90), 0)
			step(h)
			local index = table.find(h.Parts, rig)
			t.expect(index).never.toBeNil()
			local moved = h.CFrames[index :: number]
			t.expect((moved.Position - muzzle.WorldPosition).Magnitude).toBeCloseTo(0, 1e-4)
			t.expect(moved.UpVector:Dot(grip.CFrame:VectorToWorldSpace(Vector3.new(0, 0, -1))) > 0.9).toBe(true)
			-- the streak thins and fades, then the rig lets go of the barrel and pools
			step(h, math.ceil(CFG.MuzzleShot.Streak.Life / DT) + 1)
			t.expect(streak.Enabled).toBe(false)
			step(h, math.ceil(CFG.MuzzleShot.Hold / DT))
			t.expect(h.Vfx:GetStats().MuzzleRigs).toBe(0)
			t.expect(table.find(h.Parts, rig)).toBeNil()
			-- the next shot of the same ink and size takes the pooled rig back
			t.expect(h.Vfx:MuzzleShot(muzzle, muzzle.WorldPosition, FORWARD, INK, 1, false)).toBe(true)
			t.expect(#rigs(h)).toBe(1)
			h.Vfx:Destroy()
		end)

		t.it("sits on a known gun's measured tip, leaving along its yawed barrel (Grip.Muzzle is beside the tip)", function()
			local h = new()
			local model = Instance.new("Model")
			model.Name = "InkAK"
			model.Parent = h.Holder
			local grip = Instance.new("Part")
			grip.Name = "Grip"
			grip.Anchored = true
			grip.CFrame = CFrame.new(0, 4, 0) * CFrame.Angles(0, math.rad(30), 0)
			grip.Parent = model
			local muzzle = Instance.new("Attachment")
			muzzle.Name = "Muzzle"
			muzzle.Position = Vector3.new(0, 0.507, -2.082) -- the model's own, 0.37 studs beside the tip
			muzzle.Parent = grip
			local part, tip, way = ShotVfx.barrelTip(muzzle)
			t.expect(part).toBe(grip)
			t.expect((tip - CFG.MuzzleShot.Tips.InkAK).Magnitude).toBeCloseTo(0, 1e-6)
			t.expect(way).never.toBeNil()
			local barrel = grip.CFrame:VectorToWorldSpace(way :: Vector3)
			-- the barrel leaves GunYaw off the grip's -Z, toward its -X side
			t.expect(math.deg(math.acos(math.clamp(barrel:Dot(grip.CFrame.LookVector), -1, 1)))).toBeCloseTo(16, 1e-3)
			t.expect(barrel:Dot(grip.CFrame.RightVector) < 0).toBe(true)
			t.expect(h.Vfx:MuzzleShot(muzzle, muzzle.WorldPosition, barrel, INK, 1, false)).toBe(true)
			local rig = rigs(h)[1]
			t.expect((rig.Position - grip.CFrame:PointToWorldSpace(CFG.MuzzleShot.Tips.InkAK)).Magnitude).toBeCloseTo(0, 1e-4)
			t.expect(rig.CFrame.UpVector:Dot(barrel)).toBeCloseTo(1, 1e-4)
			-- it rides the grip as the gun turns
			grip.CFrame = CFrame.new(3, 5, 1) * CFrame.Angles(0.2, -0.5, 0)
			step(h)
			local index = table.find(h.Parts, rig)
			t.expect(index).never.toBeNil()
			local moved = h.CFrames[index :: number]
			t.expect((moved.Position - grip.CFrame:PointToWorldSpace(CFG.MuzzleShot.Tips.InkAK)).Magnitude).toBeCloseTo(0, 1e-4)
			t.expect(moved.UpVector:Dot(grip.CFrame:VectorToWorldSpace(way :: Vector3))).toBeCloseTo(1, 1e-4)
			-- a gun not listed (or a placeholder barrel): the attachment itself, no barrel way
			local _, plain = gun(h, CFrame.new(10, 4, 0))
			local _, at, none = ShotVfx.barrelTip(plain)
			t.expect((at - plain.Position).Magnitude).toBeCloseTo(0, 1e-6)
			t.expect(none).toBeNil()
			for _, id in { "InkAK", "InkBurstRifle", "InkShotgun", "InkSniper", "InkRPG", "InkPistol" } do
				t.expect((CFG.MuzzleShot.Tips :: any)[id]).never.toBeNil()
			end
			h.Vfx:Destroy()
		end)

		t.it("is bigger for pellets and big guns, smaller right under the camera, and falls back off its barrel", function()
			local camera = Vector3.new(0, 4.5, 30)
			local h = new({
				Camera = function(): Vector3
					return camera
				end,
			})
			local _, rifle = gun(h, CFrame.new(0, 4, 0))
			local _, shotgun = gun(h, CFrame.new(6, 4, 0))
			local _, sniper = gun(h, CFrame.new(12, 4, 0))
			h.Vfx:MuzzleShot(rifle, rifle.WorldPosition, FORWARD, INK, 1, false)
			h.Vfx:MuzzleShot(shotgun, shotgun.WorldPosition, FORWARD, INK, 8, false)
			h.Vfx:MuzzleShot(sniper, sniper.WorldPosition, FORWARD, INK, 1, true)
			local sizes = {}
			for _, rig in rigs(h) do
				local flash = rig:FindFirstChild("Flash") :: Attachment
				sizes[math.floor(rig.Position.X + 0.5)] = lastSize(emitterNames(flash).MuzzleFlash)
			end
			t.expect(sizes[0]).toBeCloseTo(1.1, 1e-4)
			t.expect(sizes[6]).toBeCloseTo(1.1 * CFG.MuzzleShot.MaxScale, 1e-4) -- 8 pellets: 1 + 7 x 0.06, capped
			t.expect(sizes[12]).toBeCloseTo(1.1 * CFG.MuzzleShot.Big, 1e-4)
			-- globs: the rifle's, the blast's (+1 per 3 extra pellets), the big gun's
			t.expect(h.Vfx:GetStats().Blobs).toBe(CFG.MuzzleShot.Globs + (CFG.MuzzleShot.Globs + 2) + CFG.MuzzleShot.BigGlobs)
			-- first person: the view gun's tip a few studs from the camera
			camera = rifle.WorldPosition + Vector3.new(0.8, 1, 3)
			h.Vfx:MuzzleShot(rifle, rifle.WorldPosition, FORWARD, INK, 1, false)
			local near: BasePart? = nil
			for _, rig in rigs(h) do
				if (rig.Position - rifle.WorldPosition).Magnitude < 0.01 then
					near = rig
				end
			end
			t.expect(near).never.toBeNil()
			local nearFlash = (near :: BasePart):FindFirstChild("Flash") :: Attachment
			t.expect(lastSize(emitterNames(nearFlash).MuzzleFlash)).toBeCloseTo(1.1 * CFG.MuzzleShot.Near.Scale, 1e-4)
			-- not this shot's barrel: too far from where it left, or gone; the caller splashes instead
			t.expect(h.Vfx:MuzzleShot(rifle, rifle.WorldPosition + Vector3.new(0, 0, CFG.MuzzleShot.MaxGap + 1), FORWARD, INK, 1, false)).toBe(false)
			local _, lost = gun(h, CFrame.new(30, 4, 0))
			lost.Parent = nil
			t.expect(h.Vfx:MuzzleShot(lost, lost.WorldPosition, FORWARD, INK, 1, false)).toBe(false)
			t.expect(h.Vfx:MuzzleShot(rifle, rifle.WorldPosition, Vector3.zero, INK, 1, false)).toBe(false)
			-- too far from the camera to see: handled (no splash), nothing drawn
			camera = Vector3.new(0, 0, 5000)
			local before = h.Vfx:GetStats().MuzzleShots
			t.expect(h.Vfx:MuzzleShot(rifle, rifle.WorldPosition, FORWARD, INK, 1, false)).toBe(true)
			t.expect(h.Vfx:GetStats().MuzzleShots).toBe(before)
			h.Vfx:Destroy()
		end)

		t.it("follows the time scale and texture fallbacks, stays put when its gun goes, flashes only over budget", function()
			local h = new()
			local grip, barrel = gun(h, CFrame.new(0, 4, 0))
			h.Vfx:MuzzleShot(barrel, barrel.WorldPosition, FORWARD, INK, 1, false)
			local rig = rigs(h)[1]
			local emitters = emitterNames(rig:FindFirstChild("Flash") :: Attachment)
			h.Vfx:SetTimeScale(0)
			t.expect(emitters.MuzzleRing.TimeScale).toBe(0)
			h.Vfx:SetTimeScale(1)
			t.expect(emitters.MuzzleRing.TimeScale).toBe(1)
			h.Vfx:SetTextureOk(SPLAT, false)
			t.expect(emitters.MuzzleFlash.Texture).toBe(CFG.Fallbacks[SPLAT].Texture)
			h.Vfx:SetTextureOk(SPLAT, true)
			t.expect(emitters.MuzzleFlash.Texture).toBe(SPLAT)
			-- the gun goes mid-flash: the rig stays where it was, then pools
			local at = rig.Position
			grip:Destroy()
			step(h)
			t.expect(table.find(h.Parts, rig)).toBeNil()
			t.expect((rig.Position - at).Magnitude).toBeCloseTo(0, 1e-4)
			step(h, math.ceil(CFG.MuzzleShot.Hold / DT))
			t.expect(h.Vfx:GetStats().MuzzleRigs).toBe(0)
			-- a frame of more shots than the tier's impact budget: the extra ones draw only their flash
			step(h)
			local budget = CFG.Quality.High.MaxImpactsPerFrame
			local emitted = h.Vfx:GetStats().Emitted
			local blobs = h.Vfx:GetStats().BlobsSpawned
			for index = 1, budget + 3 do
				local _, other = gun(h, CFrame.new(index * 3, 4, 10))
				h.Vfx:MuzzleShot(other, other.WorldPosition, FORWARD, INK, 1, false)
			end
			local full = 1 + CFG.Emitters.MuzzleSpikes.EmitCount + 1
			t.expect(h.Vfx:GetStats().Emitted - emitted).toBe(budget * full + 3)
			t.expect(h.Vfx:GetStats().BlobsSpawned - blobs).toBe(budget * CFG.MuzzleShot.Globs)
			h.Vfx:Destroy()
		end)

		t.it("keeps one rig per barrel, thins on Low, drips off the barrel now and then, and cleans up", function()
			local high = new({ Tier = "High", Random = Random.new(11) })
			local _, barrel = gun(high, CFrame.new(0, 4, 0))
			for _ = 1, 40 do
				high.Vfx:MuzzleShot(barrel, barrel.WorldPosition, FORWARD, INK, 1, false)
				step(high, math.ceil(CFG.MuzzleShot.DribbleEvery / DT) + 1)
			end
			t.expect(#rigs(high)).toBe(1) -- the same barrel, the same rig
			local dribbles = high.Vfx:GetStats().DripsSpawned
			t.expect(dribbles > 0 and dribbles < 40).toBe(true) -- a chance per shot (the tier's Dribble)
			-- rapid fire: at most one drip per DribbleEvery
			local before = high.Vfx:GetStats().DripsSpawned
			for _ = 1, 30 do
				high.Vfx:MuzzleShot(barrel, barrel.WorldPosition, FORWARD, INK, 1, false)
				step(high, 1)
			end
			t.expect(high.Vfx:GetStats().DripsSpawned - before <= math.ceil(30 * DT / CFG.MuzzleShot.DribbleEvery) + 1).toBe(true)
			-- past MaxRigs barrels, the least recently fired gives its rig up
			for index = 1, CFG.MuzzleShot.MaxRigs + 3 do
				local _, other = gun(high, CFrame.new(index * 4, 4, 20))
				high.Vfx:MuzzleShot(other, other.WorldPosition, FORWARD, INK, 1, false)
			end
			t.expect(high.Vfx:GetStats().MuzzleRigs).toBe(CFG.MuzzleShot.MaxRigs)
			t.expect(#rigs(high)).toBe(CFG.MuzzleShot.MaxRigs)
			-- the first barrel (fired least recently) gave its rig up: no rig sits on it any more
			for _, rig in rigs(high) do
				t.expect((rig.Position - barrel.WorldPosition).Magnitude > 0.5).toBe(true)
			end
			high.Vfx:Clear()
			t.expect(high.Vfx:GetStats().MuzzleRigs).toBe(0)
			high.Vfx:Destroy()
			t.expect(#rigs(high)).toBe(0)
			-- Low: the flash and its spikes (halved), no ring, no drips
			local low = new({ Tier = "Low" })
			local _, lowBarrel = gun(low, CFrame.new(0, 4, 0))
			local emitted = low.Vfx:GetStats().Emitted
			for _ = 1, 20 do
				low.Vfx:MuzzleShot(lowBarrel, lowBarrel.WorldPosition, FORWARD, INK, 1, false)
				step(low, 25)
			end
			local per = 1 + ShotVfx.scaleCount(CFG.Emitters.MuzzleSpikes.EmitCount, CFG.Quality.Low.CountScale)
			t.expect(low.Vfx:GetStats().Emitted - emitted).toBe(20 * per)
			t.expect(low.Vfx:GetStats().DripsSpawned).toBe(0)
			low.Vfx:Destroy()
		end)
	end)

