--!strict
-- Chat 12 wiring: every launch weapon has its client archetype and server behaviour, well-formed
-- WeaponConfig entries and archetype blocks, muzzles inside the validation bound, and the bot-use
-- helpers (profiles, request shapes, charger hold inversion, slosher aim).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local NetworkConfig = require(ReplicatedStorage.Shared.Config.NetworkConfig)
local ArchetypeRegistry = require(ReplicatedStorage.Shared.Weapons.ArchetypeRegistry)
local ShotMath = require(ReplicatedStorage.Shared.Weapons.ShotMath)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local BotUse = require(ServerScriptService.Server.Bots.BotUse) -- (audit 2026-11-13, round 4: shared#37) server only
local ChargerRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.ChargerRules)
local DualiesRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.DualiesRules)
local RollerRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.RollerRules)
local SlosherRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.SlosherRules)
local SplatlingRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.SplatlingRules)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local ArchetypeFixtures = require(script.Parent.Support.ArchetypeFixtures)

-- The archetype weapons (2026-10-03: the Dualies archetype has no weapon left; its fixture is checked below).
local WEAPONS = { "SwellRoller", "InkRPG", "TidebucketSlosher", "InkSniper", "GyreSplatling" }
local ValidationConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig) -- (audit 2026-11-12, D4 / shared#3) server only
local MUZZLE_BOUND = ValidationConfig.Network.MaxMuzzleOffset + ValidationConfig.Weapon.MuzzleSlack

local function numericBlock(block: any): boolean
	if type(block) ~= "table" then
		return false
	end
	for _, value in block do
		if type(value) == "number" and value ~= value then
			return false
		end
	end
	return true
end

return function(t: TestKit.Context)
	t.it("implements all six archetypes on both sides with valid entries", function()
		local services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
		local behaviours = services:WaitForChild("WeaponService"):WaitForChild("Archetypes")
		for _, id in WEAPONS do
			local definition = WeaponData.Require(id)
			t.expect(WeaponData.Validate(definition)).toEqual({})
			t.expect(ArchetypeRegistry.IsImplemented(id)).toBe(true)
			local module = ArchetypeRegistry.Get(definition.Archetype)
			t.expect(module).never.toBeNil()
			t.expect(type((module :: any).RenderRemoteShot)).toBe("function")
			local behaviour = (require :: any)(behaviours:WaitForChild(definition.Archetype))
			t.expect(behaviour.Archetype).toBe(definition.Archetype)
			t.expect(type(behaviour.Resolve)).toBe("function")
			t.expect(numericBlock((definition :: any)[definition.Archetype])).toBe(true)
			t.expect(definition.Reticle).toBe(definition.Archetype)
		end
		-- the Dualies archetype is still implemented on both sides (no weapon uses it)
		local dualies: any = ArchetypeFixtures.TwinfinDualies
		t.expect(WeaponData.Validate(dualies)).toEqual({})
		t.expect(ArchetypeRegistry.Get("Dualies")).never.toBeNil()
		t.expect(type((require :: any)(behaviours:WaitForChild("Dualies")).Resolve)).toBe("function")
		-- the typed rule blocks resolve
		t.expect(DualiesRules.Params(dualies).MaxRolls).toBe(2)
		t.expect(RollerRules.Params(WeaponData.Require("SwellRoller")).FlickDrops).toBe(9)
		t.expect(SlosherRules.Params(WeaponData.Require("TidebucketSlosher")).Globs).toBe(8)
		t.expect(ChargerRules.Params(WeaponData.Require("InkSniper")).ChargeTime).toBe(0.65) -- (2026-11-03, weapon balance; wave H 0.55, INKWAVE 1.0)
		t.expect(SplatlingRules.Params(WeaponData.Require("GyreSplatling")).ChargeTime).toBe(0.85)
	end)

	t.it("keeps every claimed origin inside the server's muzzle bound", function()
		local feet = Vector3.new(10, 2, 10)
		local chest = ShotMath.GetChest(feet)
		for _, direction in { Vector3.new(0, 0, -1), Vector3.new(1, 0.6, 0).Unit, Vector3.new(-0.3, -0.8, 0.5).Unit } do
			local right = ShotMath.GetMuzzle(chest, direction)
			local left = DualiesRules.MirrorOrigin(right, direction)
			t.expect((left - chest).Magnitude).toBeCloseTo((right - chest).Magnitude, 1e-4)
			t.expect((left - chest).Magnitude).toBeLessThan(MUZZLE_BOUND)
			local flick = RollerRules.LaunchOrigin(WeaponData.Require("SwellRoller"), feet, direction)
			t.expect((flick - chest).Magnitude).toBeLessThan(MUZZLE_BOUND)
		end
	end)

	t.it("gives bots profiles and request helpers per archetype", function()
		local charger = BotUse.Profile("InkSniper")
		t.expect(charger.Style).toBe("Charge")
		-- Chat 42: the ranges grew x1.28, the bots' fight distances did not (INKWAVE's 0.8 / 0.7 of the old ranges)
		t.expect(charger.PreferredRange).toBeCloseTo(138 * BotUse.PreferredShare.Charger, 1e-9)
		t.expect(math.abs(charger.PreferredRange - 108 * 0.8)).toBeLessThan(1)
		t.expect(math.abs(BotUse.Profile("InkAK").PreferredRange - 50 * 0.7)).toBeLessThan(1)
		t.expect(math.abs(BotUse.Profile("InkBurstRifle").PreferredRange - 60 * 0.7)).toBeLessThan(1)
		t.expect(BotUse.Profile("SwellRoller").PreferredRange).toBe(2)
		t.expect(BotUse.Profile("InkBurstRifle").Style).toBe("Auto")
		t.expect(BotUse.Profile("InkBurstRifle").CanDodge).toBe(false)
		t.expect(BotUse.Profile("InkRPG").StreamsActions).toBe(false)
		local definition = WeaponData.Require("InkSniper")
		for _, distance in { 30, 60, 80, 108, 138 } do
			local hold = BotUse.ChargerHold("InkSniper", distance)
			t.expect(ChargerRules.Range(definition, ChargerRules.ChargeAt(definition, hold))).toBeGreaterThanOrEqual(math.min(distance, definition.Range) - 1e-6)
		end
		-- beyond the full-charge range: hold the whole charge time (wave H: 0.55 s)
		t.expect(BotUse.ChargerHold("InkSniper", 200)).toBeCloseTo(ChargerRules.Params(definition).ChargeTime, 1e-9)
		local direction, charge = BotUse.SlosherAim("TidebucketSlosher", Vector3.new(0, 4, 0), Vector3.new(0, 0, -20))
		t.expect(direction.Magnitude).toBeCloseTo(1, 1e-5)
		t.expect(charge).toBeGreaterThan(0)
		local request = BotUse.Fire("InkSniper", 3, Vector3.zero, Vector3.new(0, 0, -2), 10, 0.5)
		t.expect(request.Direction).toEqual(Vector3.new(0, 0, -1))
		t.expect(request.Charge).toBe(0.5)
		t.expect(BotUse.Action("InkSniper", 1, "BeginPrimary", 10).Action).toBe("BeginPrimary")
		t.expect(BotUse.Dodge(1, Vector3.new(1, 5, 0), 10).Direction).toEqual(Vector3.new(1, 0, 0))
	end)
end
