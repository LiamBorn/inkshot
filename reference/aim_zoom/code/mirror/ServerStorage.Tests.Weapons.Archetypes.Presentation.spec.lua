--!strict
-- Chat 12 presentation hooks: sound loops (charge / spin / roll), weapon one-shots (full charge, spin
-- ready / wind-down, dodge, blaster boom, slosh landing) and predicted impacts reported for
-- WeaponController.LocalImpact (Chat 19's FX/audio integration).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Blaster = require(ReplicatedStorage.Shared.Weapons.Archetypes.Blaster)
local Charger = require(ReplicatedStorage.Shared.Weapons.Archetypes.Charger)
local Dualies = require(ReplicatedStorage.Shared.Weapons.Archetypes.Dualies)
local Roller = require(ReplicatedStorage.Shared.Weapons.Archetypes.Roller)
local Slosher = require(ReplicatedStorage.Shared.Weapons.Archetypes.Slosher)
local Splatling = require(ReplicatedStorage.Shared.Weapons.Archetypes.Splatling)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local FakeClient = require(script.Parent.Support.FakeClient)
local ArchetypeFixtures = require(script.Parent.Support.ArchetypeFixtures)

local FRAME = FakeClient.FRAME

local function cues(h: any, name: string): number
	local count = 0
	for _, entry in h.Cues do
		if entry.Cue == name then
			count += 1
		end
	end
	return count
end

return function(t: TestKit.Context)
	t.it("loops the charger charge and cues the full charge once", function()
		local h = FakeClient.new(Charger, "InkSniper")
		t.expect((h.Weapon:GetLoop())).toBeNil()
		h.Weapon:BeginPrimary()
		FakeClient.Run(h, 0.5)
		local cue, pitch = h.Weapon:GetLoop()
		t.expect(cue).toBe("ChargerCharge")
		t.expect(pitch).toBeGreaterThan(1)
		FakeClient.Run(h, 1.0)
		t.expect(cues(h, "ChargerFull")).toBe(1)
		h.Weapon:EndPrimary()
		FakeClient.Run(h, FRAME)
		t.expect((h.Weapon:GetLoop())).toBeNil()
	end)

	t.it("spins the splatling loop, cues ready at full and the wind-down after the stream", function()
		local h = FakeClient.new(Splatling, "GyreSplatling")
		h.Weapon:BeginPrimary()
		FakeClient.Run(h, 0.9)
		t.expect((h.Weapon:GetLoop())).toBe("SplatlingSpin")
		t.expect(cues(h, "SplatlingReady")).toBe(1)
		h.Weapon:EndPrimary()
		FakeClient.Run(h, 0.5)
		t.expect((h.Weapon:GetLoop())).toBe("SplatlingSpin")
		FakeClient.Run(h, 1.5)
		t.expect(cues(h, "SplatlingWind")).toBe(1)
		t.expect((h.Weapon:GetLoop())).toBeNil()
	end)

	t.it("loops the roller drum only while rolling", function()
		local h = FakeClient.new(Roller, "SwellRoller")
		h.Weapon:BeginPrimary()
		FakeClient.Run(h, 0.2)
		t.expect((h.Weapon:GetLoop())).toBeNil() -- winding up the flick
		FakeClient.Run(h, 0.5)
		local cue, _, volume = h.Weapon:GetLoop()
		t.expect(cue).toBe("RollLoop")
		t.expect(volume).toBeGreaterThan(0)
		h.Weapon:EndPrimary()
		FakeClient.Run(h, FRAME)
		t.expect((h.Weapon:GetLoop())).toBeNil()
	end)

	t.it("cues the dodge roll", function()
		local h = FakeClient.new(Dualies, ArchetypeFixtures.TwinfinDualies)
		h.Move = Vector3.new(0, 0, 1)
		h.Weapon:BeginPrimary()
		FakeClient.Run(h, 0.1)
		t.expect(h.Weapon:HandleJumpPressed()).toBe(true)
		t.expect(cues(h, "DodgeRoll")).toBe(1)
	end)

	t.it("booms at blaster bursts and splashes at the slosher head's landing", function()
		local blaster = FakeClient.new(Blaster, ArchetypeFixtures.PopperBlaster)
		blaster.Weapon:BeginPrimary()
		local shell = FakeClient.Run(blaster, FRAME)[1]
		blaster.Weapon:RenderShot(shell)
		blaster.Renderer.Spawned[1].Data.OnExpire(Vector3.new(0, 4, -43))
		t.expect(cues(blaster, "BlasterBoom")).toBe(1)
		t.expect(blaster.Cues[1].Position).toEqual(Vector3.new(0, 4, -43))

		local slosher = FakeClient.new(Slosher, "TidebucketSlosher")
		slosher.Weapon:BeginPrimary()
		local throw = FakeClient.Run(slosher, 0.2)[1]
		slosher.Weapon:RenderShot(throw)
		local landing = { Position = Vector3.new(0, 0, -20), Normal = Vector3.yAxis, Predicted = true }
		slosher.Renderer.Spawned[1].Data.OnImpact(landing)
		slosher.Renderer.Spawned[2].Data.OnImpact(landing)
		t.expect(cues(slosher, "SloshLand")).toBe(1) -- the head glob only
		t.expect(#slosher.LocalImpacts).toBe(2) -- every predicted glob impact reaches LocalImpact
	end)

	t.it("reports predicted impacts to LocalImpact, not confirmed ones", function()
		local h = FakeClient.new(Dualies, ArchetypeFixtures.TwinfinDualies)
		h.Weapon:RenderImpact({ Position = Vector3.zero, Normal = Vector3.yAxis, Predicted = true })
		h.Weapon:RenderImpact({ Position = Vector3.zero, Normal = Vector3.yAxis, Predicted = false })
		t.expect(#h.LocalImpacts).toBe(1)
		t.expect(#h.Renderer.Impacts).toBe(2)
	end)
end
