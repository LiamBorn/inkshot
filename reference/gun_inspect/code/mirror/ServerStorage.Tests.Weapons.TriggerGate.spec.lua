--!strict
-- (2026-10-08) TriggerGate (WeaponController): a new life starts with the trigger up. The user's bug: shooting
-- while getting splatted kept the gun firing right after the respawn (Fire was still held through the death
-- screen). Held Fire from a time the combatant was not alive never pulls the trigger until it is released while
-- alive or pressed afresh while alive.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local TriggerGate = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.WeaponController.TriggerGate)

return function(t: TestKit.Context)
	t.describe("TriggerGate", function()
		t.it("starts shut and opens once the trigger is up while alive", function()
			local gate = TriggerGate.new()
			t.expect(TriggerGate.IsOpen(gate)).toBe(false)
			TriggerGate.Step(gate, true, false)
			t.expect(TriggerGate.IsOpen(gate)).toBe(true)
			TriggerGate.Step(gate, true, true) -- firing normally keeps it open
			t.expect(TriggerGate.IsOpen(gate)).toBe(true)
		end)

		t.it("keeps a trigger held through a splat and the respawn from firing until it is released", function()
			local gate = TriggerGate.new()
			TriggerGate.Step(gate, true, true)
			t.expect(TriggerGate.IsOpen(gate)).toBe(false) -- held since before this life (the deploy click)
			TriggerGate.Step(gate, true, false)
			TriggerGate.Step(gate, true, true) -- firing
			t.expect(TriggerGate.IsOpen(gate)).toBe(true)
			TriggerGate.Step(gate, false, true) -- splatted while firing
			t.expect(TriggerGate.IsOpen(gate)).toBe(false)
			TriggerGate.Step(gate, false, true) -- the death screen, still held
			TriggerGate.Step(gate, true, true) -- respawned, still held: the bug fired here
			t.expect(TriggerGate.IsOpen(gate)).toBe(false)
			TriggerGate.Step(gate, true, false) -- released in the new life
			t.expect(TriggerGate.IsOpen(gate)).toBe(true)
		end)

		t.it("ignores presses while not alive, opens on a real press while alive", function()
			local gate = TriggerGate.new()
			TriggerGate.Step(gate, false, false) -- dead
			t.expect(TriggerGate.Press(gate, false, true)).toBe(false) -- a click on the death screen
			TriggerGate.Step(gate, true, true) -- held into the respawn
			t.expect(TriggerGate.IsOpen(gate)).toBe(false)
			-- a context change re-pressing the still-held trigger is not a fresh pull
			t.expect(TriggerGate.Press(gate, true, false)).toBe(false)
			-- a fresh press while alive (released and pressed again within one frame) fires at once
			t.expect(TriggerGate.Press(gate, true, true)).toBe(true)
			t.expect(TriggerGate.IsOpen(gate)).toBe(true)
		end)

		t.it("lets presses through an open gate", function()
			local gate = TriggerGate.new()
			TriggerGate.Step(gate, true, false)
			t.expect(TriggerGate.Press(gate, true, true)).toBe(true)
			t.expect(TriggerGate.Press(gate, true, false)).toBe(true) -- the map closing re-presses a held trigger
		end)
	end)
end
