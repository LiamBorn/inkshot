--!strict
-- WeaponConfig specs: ids match ItemCatalog, every entry is well formed, the InkAK carries the
-- INKWAVE 53b9aa3 numbers (x4 studs per metre), and archetype modules exist where promised.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local NetworkConfig = require(ReplicatedStorage.Shared.Config.NetworkConfig)
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)
local ArchetypeRegistry = require(ReplicatedStorage.Shared.Weapons.ArchetypeRegistry)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

return function(t: TestKit.Context)
	t.it("uses exactly the ItemCatalog weapon ids, with matching archetypes and specials", function()
		local catalogIds: { string } = {}
		for id, item in ItemCatalog.Items :: any do
			if item.Kind == "Weapon" then
				table.insert(catalogIds, id)
				local definition = WeaponData.Get(id)
				t.expect(definition).never.toBeNil()
				if definition ~= nil then
					t.expect(definition.Archetype).toBe(item.Archetype)
					t.expect(definition.SpecialId).toBe(item.DefaultSpecialId)
				end
			end
		end
		table.sort(catalogIds)
		t.expect(WeaponData.GetIds()).toEqual(catalogIds)
		t.expect(#catalogIds).toBe(9)
	end)

	t.it("has well-formed entries whose Id matches their key", function()
		for id, definition in WeaponConfig.Weapons :: any do
			t.expect(definition.Id).toBe(id)
			local problems = WeaponData.Validate(definition)
			if #problems > 0 then
				t.fail(string.format("%s: %s", id, table.concat(problems, "; ")))
			end
		end
		t.expect(#WeaponData.Validate({ Id = "Broken" })).toBeGreaterThan(3)
		t.expect(WeaponData.IsWeapon("InkAK")).toBe(true)
		t.expect(WeaponData.IsWeapon("Nope")).toBe(false)
		t.expect(WeaponData.IsWeapon(42)).toBe(false)
	end)

	t.it("carries the INKWAVE 53b9aa3 InkAK numbers", function()
		local spritzer = WeaponData.Require("InkAK")
		local projectile = assert(spritzer.Projectile)
		local spread = assert(spritzer.Spread)
		local paint = assert(spritzer.Paint)
		t.expect(spritzer.Archetype).toBe("Shooter")
		t.expect(spritzer.FireInterval).toBe(0.1)
		t.expect(spritzer.Damage).toBe(34) -- wave H (Chat 32): 200 HP balance (INKWAVE 36 at 100 HP)
		t.expect(spritzer.InkCost).toBe(0.95)
		-- Chat 42 (the user's "bullets should travel further"): a faster, flatter round, Range x1.28 (INKWAVE:
		-- 12.5 m, 34 m/s, 0.13 s straight)
		t.expect(spritzer.Range).toBe(16 * 4)
		t.expect(spritzer.MoveSpeedFiring).toBeCloseTo(4.6 * 4, 1e-5)
		t.expect(spritzer.SpecialPoints).toBe(190)
		t.expect(projectile.Speed).toBe(40 * 4)
		-- straight shots (2026-10-12, the user's "shoot straight, a little drop"): straight across the whole Range,
		-- then a lighter gravity and drag (was 0.18 s straight, 112, 0.8, 1.2 s)
		t.expect(projectile.StraightTime).toBe(0.4)
		t.expect(projectile.StraightTime * projectile.Speed).toBeCloseTo(spritzer.Range, 1e-9)
		t.expect(projectile.Gravity).toBe(25 * 4)
		t.expect(projectile.Drag).toBe(0.5)
		t.expect(projectile.Lifetime).toBe(0.8)
		t.expect(projectile.Radius).toBeCloseTo(0.15 * 4, 1e-5)
		t.expect(spread.Ground).toBe(5.5)
		t.expect(spread.Air).toBe(11)
		t.expect(spread.FirstShotScale).toBe(0.45)
		t.expect(spread.BloomPerShot).toBe(0.3)
		t.expect(spread.BloomRecoveryTime).toBe(0.28)
		t.expect(paint.ImpactRadius).toBeCloseTo(0.85 * 4, 1e-5)
		t.expect(paint.TrailRadius).toBeCloseTo(0.44 * 4, 1e-5)
		t.expect(paint.TrailEvery).toBeCloseTo(1.05 * 4, 1e-5)
		t.expect(paint.TrailFirst).toBeCloseTo(2.5 * 4, 1e-5)
		-- wave H: 6 body hits to splat 200 HP (0.5 s at 10 shots/s)
		t.expect(spritzer.Damage * 5).toBeLessThan(200)
		t.expect(spritzer.Damage * 6).toBeGreaterThanOrEqual(200)
	end)

	t.it("keeps the framework muzzle inside the network muzzle bound", function()
		local framework = WeaponData.Framework
		local offset = Vector3.new(framework.MuzzleRight, framework.MuzzleUp, framework.MuzzleForward).Magnitude
		local maxMuzzle = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Network.MaxMuzzleOffset -- (audit 2026-11-12, D4 / shared#3) server only
		t.expect(offset).toBeLessThan(maxMuzzle)
		t.expect(framework.MuzzleFallbackForward).toBeLessThan(maxMuzzle)
	end)

	t.it("ships the Shooter archetype on both sides (client module + server behaviour)", function()
		local client = ArchetypeRegistry.Get("Shooter")
		t.expect(client).never.toBeNil()
		t.expect(ArchetypeRegistry.IsImplemented("InkAK")).toBe(true)
		local services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
		local behaviour = services:WaitForChild("WeaponService"):WaitForChild("Archetypes"):FindFirstChild("Shooter")
		t.expect(behaviour).never.toBeNil()
		t.expect(ArchetypeRegistry.Get("NotAnArchetype")).toBeNil()
	end)
end
