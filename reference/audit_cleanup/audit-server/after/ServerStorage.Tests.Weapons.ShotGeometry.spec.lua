--!strict
-- Shot geometry specs: hurtbox capsules, muzzle placement / convergence and the aim snapshot codec.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NetworkConfig = require(ReplicatedStorage.Shared.Config.NetworkConfig)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local AimCodec = require(ReplicatedStorage.Shared.Weapons.AimCodec)
local Hurtbox = require(ReplicatedStorage.Shared.Weapons.Hurtbox)
local ShotMath = require(ReplicatedStorage.Shared.Weapons.ShotMath)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local SPRITZER_RADIUS = assert(WeaponData.Require("InkAK").Projectile).Radius

return function(t: TestKit.Context)
	t.describe("Hurtbox", function()
		t.it("computes exact segment distances", function()
			local distance, fraction = Hurtbox.SegmentDistance(Vector3.new(-5, 2, 3), Vector3.new(5, 2, 3), Vector3.zero, Vector3.new(0, 4, 0))
			t.expect(distance).toBeCloseTo(3, 1e-5)
			t.expect(fraction).toBeCloseTo(0.5, 1e-5)
			-- parallel segments
			t.expect((Hurtbox.SegmentDistance(Vector3.new(1, 0, 0), Vector3.new(1, 3, 0), Vector3.zero, Vector3.new(0, 3, 0)))).toBeCloseTo(1, 1e-5)
			-- endpoint to endpoint
			t.expect((Hurtbox.SegmentDistance(Vector3.new(0, 10, 0), Vector3.new(0, 12, 0), Vector3.zero, Vector3.new(0, 4, 0)))).toBeCloseTo(6, 1e-5)
			-- degenerate segment (a point)
			t.expect((Hurtbox.SegmentDistance(Vector3.new(2, 1, 0), Vector3.new(2, 1, 0), Vector3.zero, Vector3.new(0, 4, 0)))).toBeCloseTo(2, 1e-5)
		end)

		t.it("hits a kid within Radius * 0.95 + projectile radius of the axis (2.04 studs for the InkAK)", function()
			local feet = Vector3.zero
			local height = Hurtbox.GetHeight(false)
			t.expect(Hurtbox.HitDistance(SPRITZER_RADIUS)).toBeCloseTo(PlayerConfig.Hurtbox.Radius * 0.95 + 0.6, 1e-5)
			local function crossAt(offset: number, y: number): number?
				return Hurtbox.TestSegment(Vector3.new(-3, y, offset), Vector3.new(3, y, offset), feet, height, SPRITZER_RADIUS)
			end
			-- first contact: sqrt(x^2 + 2^2) = 2.044 at x = -0.4218 -> fraction (3 - 0.4218) / 6
			t.expect(crossAt(2.0, 3)).toBeCloseTo(0.4297, 1e-3)
			t.expect(crossAt(0, 3)).toBeCloseTo((3 - 2.044) / 6, 1e-3)
			t.expect(crossAt(2.1, 3)).toBeNil()
			-- the axis runs from feet + r to feet + h - r: a shot skimming 1.5 studs above the head misses
			t.expect(crossAt(0, height + 1.5)).toBeNil()
			t.expect(crossAt(0, height - 0.5)).never.toBeNil()
		end)

		t.it("shrinks squids to a sphere around feet + radius", function()
			local height = Hurtbox.GetHeight(true)
			local bottom, top = Hurtbox.GetAxis(Vector3.zero, height)
			t.expect(bottom).toEqual(top)
			t.expect(bottom.Y).toBeCloseTo(PlayerConfig.Hurtbox.Radius, 1e-5)
			t.expect(Hurtbox.TestSegment(Vector3.new(-3, 1.5, 0), Vector3.new(3, 1.5, 0), Vector3.zero, height, SPRITZER_RADIUS)).never.toBeNil()
			t.expect(Hurtbox.TestSegment(Vector3.new(-3, 4.5, 0), Vector3.new(3, 4.5, 0), Vector3.zero, height, SPRITZER_RADIUS)).toBeNil()
		end)

		t.it("boxes the capsule for GetHistoricalHitbox", function()
			local cframe, size = Hurtbox.ToBox(Vector3.new(4, 1, 2), 5.8)
			t.expect(cframe.Position).toBeCloseTo(Vector3.new(4, 3.9, 2), 1e-5)
			t.expect(size).toBeCloseTo(Vector3.new(3.04, 5.8, 3.04), 1e-5)
		end)
	end)

	t.describe("ShotMath", function()
		t.it("places the gameplay muzzle right of and ahead of the chest, inside the server's tolerance", function()
			local feet = Vector3.new(10, 0, 10)
			local chest = ShotMath.GetChest(feet)
			t.expect(chest).toEqual(Vector3.new(10, WeaponData.Framework.ChestHeightKid, 10))
			local aim = Vector3.new(0, 0, -1)
			local muzzle = ShotMath.GetMuzzle(chest, aim)
			t.expect((muzzle - chest).Magnitude).toBeLessThan(require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Network.MaxMuzzleOffset)
			t.expect(muzzle.X).toBeGreaterThan(chest.X) -- right-handed when aiming along -Z
			t.expect(muzzle.Z).toBeLessThan(chest.Z)
			t.expect(ShotMath.GetFallbackOrigin(chest, aim)).toBeCloseTo(chest + aim * WeaponData.Framework.MuzzleFallbackForward, 1e-5)
		end)

		t.it("converges on the aim point, or falls back to the camera ray when it is too close or behind", function()
			local muzzle = Vector3.new(0, 4, 0)
			local forward = Vector3.new(0, 0, -1)
			local far = Vector3.new(6, 2, -40)
			t.expect(ShotMath.Converge(muzzle, far, forward)).toBeCloseTo((far - muzzle).Unit, 1e-5)
			t.expect(ShotMath.Converge(muzzle, Vector3.new(0, 4, -5), forward)).toEqual(forward)
			t.expect(ShotMath.Converge(muzzle, Vector3.new(0, 4, 30), forward)).toEqual(forward)
		end)

		t.it("maps root centres to feet with the rig's feet offset", function()
			t.expect(ShotMath.GetFeet(Vector3.new(0, 10, 0)).Y).toBeCloseTo(10 - (PlayerConfig.Body.KidBodyLift + PlayerConfig.Body.Radius), 1e-5)
		end)
	end)

	t.describe("AimCodec", function()
		t.it("round-trips aims within 16-bit precision and wraps yaw", function()
			local data = AimCodec.Encode({
				{ CombatantId = 1, Yaw = 1.25, Pitch = -0.4 },
				{ CombatantId = 65535, Yaw = 3 * math.pi, Pitch = 2 },
			})
			t.expect(buffer.len(data)).toBe(12)
			local entries = AimCodec.Decode(data)
			t.expect(entries).never.toBeNil()
			local list = entries :: { AimCodec.AimEntry }
			t.expect(list[1].CombatantId).toBe(1)
			t.expect(list[1].Yaw).toBeCloseTo(1.25, 1e-3)
			t.expect(list[1].Pitch).toBeCloseTo(-0.4, 1e-3)
			t.expect(list[2].CombatantId).toBe(65535)
			t.expect(math.abs(list[2].Yaw)).toBeCloseTo(math.pi, 1e-3)
			t.expect(list[2].Pitch).toBeCloseTo(math.pi / 2, 1e-3)
		end)

		t.it("skips ids that do not fit and rejects malformed buffers", function()
			local data = AimCodec.Encode({
				{ CombatantId = 70000, Yaw = 0, Pitch = 0 },
				{ CombatantId = 2.5, Yaw = 0, Pitch = 0 },
				{ CombatantId = 3, Yaw = 0 / 0, Pitch = 0 },
			})
			t.expect(buffer.len(data)).toBe(0)
			t.expect(AimCodec.Decode(buffer.create(7))).toBeNil()
			t.expect(AimCodec.Decode("nope")).toBeNil()
			t.expect(AimCodec.Decode(buffer.create(12), 1)).toBeNil()
		end)

		t.it("fits a full lobby in one unreliable snapshot", function()
			local entries = {}
			for id = 1, WeaponData.Framework.Aim.MaxEntriesPerSnapshot do
				table.insert(entries, { CombatantId = id, Yaw = 0, Pitch = 0 })
			end
			t.expect(buffer.len(AimCodec.Encode(entries))).toBeLessThan(NetworkConfig.UnreliableMaxBytes)
		end)
	end)
end
