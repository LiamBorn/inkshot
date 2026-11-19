--!strict
-- Ivory arsenal Shooter variants (2026-10-03, Archetypes/Common/ShooterRules): the Ink Burst Rifle's
-- 3-round bursts (client cadence, a started burst finishing, cut bursts, the server's FireInterval
-- hook grouping bursts like the client) and the Ink Shotgun's pellets (the shooter's prediction, the
-- server's projectiles and remote copies all fly the same directions).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local Shooter = require(ReplicatedStorage.Shared.Weapons.Archetypes.Shooter)
local ShooterRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.ShooterRules)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local FakeClient = require(script.Parent.Archetypes.Support.FakeClient)
local FakeServer = require(script.Parent.Archetypes.Support.FakeServer)

local BURST = WeaponData.Require("InkBurstRifle")
local SHOTGUN = WeaponData.Require("InkShotgun")
local AK = WeaponData.Require("InkAK")
local BURST_PARAMS = assert(BURST.Burst)
local PELLETS = assert(SHOTGUN.Pellets)

local function serverShooter(): any
	local services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
	return (require :: any)(services:WaitForChild("WeaponService"):WaitForChild("Archetypes"):WaitForChild("Shooter"))
end

local function gaps(shots: { any }): { number }
	local list = {}
	for index = 2, #shots do
		table.insert(list, shots[index].ClientTime - shots[index - 1].ClientTime)
	end
	return list
end

return function(t: TestKit.Context)
	t.describe("ShooterRules", function()
		t.it("groups shots into bursts from their times only", function()
			-- a fresh burst, its rounds, then a new burst after the last one
			t.expect(ShooterRules.BurstCount(BURST, 0, nil, 10)).toBe(1)
			t.expect(ShooterRules.BurstCount(BURST, 1, 10, 10.07)).toBe(2)
			t.expect(ShooterRules.BurstCount(BURST, 2, 10.07, 10.14)).toBe(3)
			t.expect(ShooterRules.BurstCount(BURST, 3, 10.14, 10.44)).toBe(1)
			-- a cut burst: a shot a full FireInterval later starts a new one, an earlier one continues it
			t.expect(ShooterRules.BurstCount(BURST, 1, 10, 10 + BURST.FireInterval)).toBe(1)
			t.expect(ShooterRules.BurstCount(BURST, 1, 10, 10.2)).toBe(2)
			-- spacing owed after each round
			t.expect(ShooterRules.SpacingAfter(BURST, 1)).toBe(BURST_PARAMS.ShotInterval)
			t.expect(ShooterRules.SpacingAfter(BURST, 2)).toBe(BURST_PARAMS.ShotInterval)
			t.expect(ShooterRules.SpacingAfter(BURST, 3)).toBe(BURST.FireInterval)
			t.expect(ShooterRules.SpacingAfter(BURST, 0)).toBe(BURST.FireInterval)
			-- plain shooters: every shot stands alone
			t.expect(ShooterRules.BurstCount(AK, 1, 10, 10.1)).toBe(1)
			t.expect(ShooterRules.SpacingAfter(AK, 1)).toBe(AK.FireInterval)
		end)

		t.it("draws the same pellets from the same seed, inside the cone", function()
			local direction = Vector3.new(0, 0, -1)
			local a = ShooterRules.PelletDirections(SHOTGUN, direction, 777)
			local b = ShooterRules.PelletDirections(SHOTGUN, direction, 777)
			local c = ShooterRules.PelletDirections(SHOTGUN, direction, 778)
			t.expect(#a).toBe(PELLETS.Count)
			t.expect(a).toEqual(b)
			t.expect(a[2] == c[2]).toBe(false)
			t.expect(a[1]).toEqual(direction)
			for _, pellet in a do
				t.expect(pellet.Magnitude).toBeCloseTo(1, 1e-5)
				local angle = math.deg(math.acos(math.clamp(pellet:Dot(direction), -1, 1)))
				t.expect(angle).toBeLessThan(PELLETS.Cone + 1e-3)
			end
			t.expect(ShooterRules.PelletDirections(AK, direction, 777)).toEqual({ direction })
		end)
	end)

	t.describe("Ink Burst Rifle (client)", function()
		t.it("fires 3-round bursts while held: ShotInterval inside a burst, FireInterval between bursts", function()
			local h = FakeClient.new(Shooter, "InkBurstRifle")
			h.Weapon:BeginPrimary()
			local shots = FakeClient.Run(h, 1.2)
			t.expect(#shots).toBe(9) -- bursts at 0, 0.44 and 0.88 s
			for index, gap in gaps(shots) do
				local expected = if index % 3 == 0 then BURST.FireInterval else BURST_PARAMS.ShotInterval
				t.expect(gap).toBeCloseTo(expected, 1e-6)
			end
			t.expect(h.Ink).toBeCloseTo(100 - 9 * BURST.InkCost, 1e-6)
		end)

		t.it("finishes a started burst after the trigger is released, then stops", function()
			local h = FakeClient.new(Shooter, "InkBurstRifle")
			h.Weapon:BeginPrimary()
			t.expect(#FakeClient.Run(h, FakeClient.FRAME)).toBe(1)
			h.Weapon:EndPrimary()
			t.expect(#FakeClient.Run(h, 1.0)).toBe(BURST_PARAMS.Shots - 1)
		end)

		t.it("waits a full FireInterval after a cut burst, so both sides start a new burst", function()
			local h = FakeClient.new(Shooter, "InkBurstRifle")
			h.Ink = BURST.InkCost * 1.5 -- one round, then dry
			h.Weapon:BeginPrimary()
			local shots = FakeClient.Run(h, 0.2)
			t.expect(#shots).toBe(1)
			h.Ink = 100
			local after = FakeClient.Run(h, 0.6)
			t.expect(#after > 0).toBe(true)
			t.expect(after[1].ClientTime - shots[1].ClientTime >= BURST.FireInterval - 1e-6).toBe(true)
			t.expect(ShooterRules.BurstCount(BURST, 1, shots[1].ClientTime, after[1].ClientTime)).toBe(1)
		end)
	end)

	t.describe("Ink Burst Rifle (server)", function()
		t.it("owes ShotInterval inside a burst and FireInterval after it, grouping like the client", function()
			local behaviour = serverShooter()
			local fake = FakeServer.new()
			local runtime = FakeServer.Runtime(fake, behaviour, "InkBurstRifle")
			t.expect(behaviour.FireInterval(BURST, {}, runtime)).toBe(BURST.FireInterval)
			local h = FakeClient.new(Shooter, "InkBurstRifle")
			h.Weapon:BeginPrimary()
			local shots = FakeClient.Run(h, 1.2)
			local owedInBurst = 0
			for index, shot in shots do
				if index > 1 then
					-- what the server's rate check owes this shot (before its Resolve)
					local owed = behaviour.FireInterval(BURST, {}, runtime)
					t.expect(shot.ClientTime - shots[index - 1].ClientTime).toBeCloseTo(owed, 1e-6)
					if owed == BURST_PARAMS.ShotInterval then
						owedInBurst += 1
					end
				end
				local resolved = behaviour.Resolve(fake.Context, FakeServer.FromShotSpec(fake, runtime, shot))
				t.expect((resolved.Direction - h.Weapon:GetFinalDirection(shot)).Magnitude).toBeLessThan(1e-6)
			end
			t.expect(owedInBurst).toBe(6)
			t.expect(#fake.Spawned).toBe(#shots)
			t.expect(fake.Spawned[1].Damage).toBe(BURST.Damage)
		end)
	end)

	t.describe("Ink Shotgun", function()
		t.it("predicts Count pellets per pump and the server spawns the same ones", function()
			local behaviour = serverShooter()
			local fake = FakeServer.new()
			local runtime = FakeServer.Runtime(fake, behaviour, "InkShotgun")
			local h = FakeClient.new(Shooter, "InkShotgun")
			h.Weapon:BeginPrimary()
			local shots = FakeClient.Run(h, 1.0)
			t.expect(#shots).toBe(3) -- 0, 0.45 and 0.9 s (2026-11-03 pump 0.45; was 0 and 0.6)
			t.expect(shots[2].ClientTime - shots[1].ClientTime).toBeCloseTo(SHOTGUN.FireInterval, 1e-6)
			local resolved = behaviour.Resolve(fake.Context, FakeServer.FromShotSpec(fake, runtime, shots[1]))
			t.expect(resolved.Direction).toEqual(h.Weapon:GetFinalDirection(shots[1]))
			h.Weapon:RenderShot(shots[1])
			t.expect(#h.Renderer.Spawned).toBe(PELLETS.Count)
			t.expect(#fake.Spawned).toBe(PELLETS.Count)
			for index, spec in fake.Spawned do
				t.expect(spec.Damage).toBe(SHOTGUN.Damage)
				t.expect((spec.Velocity - h.Renderer.Spawned[index].Velocity).Magnitude).toBeLessThan(1e-3)
			end
		end)

		t.it("draws remote pellets from ShotFired's direction and seed", function()
			local h = FakeClient.new(Shooter, "InkShotgun")
			local shot = {
				ShooterId = 9,
				WeaponId = "InkShotgun",
				Origin = Vector3.new(0, 5, 0),
				Direction = Vector3.new(1, 0, 0),
				Seed = 4242,
				ServerTime = 100,
			}
			Shooter.RenderRemoteShot(h.Renderer, SHOTGUN, shot :: any, Color3.new(1, 0, 0), 0)
			t.expect(#h.Renderer.Spawned).toBe(PELLETS.Count)
			local expected = ShooterRules.PelletDirections(SHOTGUN, shot.Direction, shot.Seed)
			for index, spawned in h.Renderer.Spawned do
				t.expect((spawned.Velocity.Unit - expected[index]).Magnitude).toBeLessThan(1e-5)
			end
		end)
	end)

	t.describe("Ink Pistol (semi-auto)", function()
		local PISTOL = WeaponData.Require("InkPistol")

		t.it("fires one shot per press, never while the trigger is just held", function()
			local h = FakeClient.new(Shooter, "InkPistol")
			h.Weapon:BeginPrimary()
			t.expect(#FakeClient.Run(h, 1.0)).toBe(1)
			h.Weapon:EndPrimary()
			h.Weapon:BeginPrimary()
			t.expect(#FakeClient.Run(h, 1.0)).toBe(1)
			t.expect(h.Ink).toBeCloseTo(100 - 2 * PISTOL.InkCost, 1e-6)
		end)

		t.it("keeps a press made during the cooldown and fires it one FireInterval after the last shot", function()
			local h = FakeClient.new(Shooter, "InkPistol")
			h.Weapon:BeginPrimary()
			local first = FakeClient.Run(h, FakeClient.FRAME)
			t.expect(#first).toBe(1)
			h.Weapon:EndPrimary()
			FakeClient.Run(h, 0.05)
			h.Weapon:BeginPrimary() -- inside the cooldown
			local second = FakeClient.Run(h, 0.3)
			t.expect(#second).toBe(1)
			t.expect(second[1].ClientTime - first[1].ClientTime).toBeCloseTo(PISTOL.FireInterval, 1e-6)
		end)

		t.it("clicks out of ink once per press", function()
			local h = FakeClient.new(Shooter, "InkPistol")
			h.Ink = 0
			h.Weapon:BeginPrimary()
			t.expect(#FakeClient.Run(h, 0.5)).toBe(0)
			t.expect(h.EmptyClicks).toBe(1)
		end)
	end)
end
