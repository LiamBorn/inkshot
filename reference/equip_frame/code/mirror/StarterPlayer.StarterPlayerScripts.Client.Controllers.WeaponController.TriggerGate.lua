--!strict
--[[
	TriggerGate — (2026-10-08) a new life starts with the trigger up.

	The user's bug: shooting while getting splatted kept the gun firing in the next life. The Fire input was
	still held through the death screen, so the weapon picked it up again the frame the respawn made it
	usable. Now anything held while the combatant is not alive (dead, respawning, not deployed yet) stays
	shut out until Fire is released while alive; a real press while alive opens the gate at once (a click
	faster than one frame). WeaponController steps it every frame and asks it before every trigger pull.
	Pure: specs drive it (Tests/Weapons/TriggerGate).

		TriggerGate.new(): Gate                               shut (nothing held belongs to this life yet)
		TriggerGate.Step(gate, alive, fireDown)               every frame
		TriggerGate.Press(gate, alive, physical): boolean     a Fire press; true when it may pull the trigger
		TriggerGate.IsOpen(gate): boolean
]]

export type Gate = { Open: boolean }

local TriggerGate = {}

function TriggerGate.new(): Gate
	return { Open = false }
end

-- Not alive shuts the gate; a released trigger while alive opens it.
function TriggerGate.Step(gate: Gate, alive: boolean, fireDown: boolean)
	if not alive then
		gate.Open = false
	elseif not gate.Open and not fireDown then
		gate.Open = true
	end
end

-- A Fire press: a physical press while alive is a fresh pull (it opens the gate); a press while not alive,
-- or a context change re-pressing a held trigger, only fires through an open gate.
function TriggerGate.Press(gate: Gate, alive: boolean, physical: boolean): boolean
	if alive and physical then
		gate.Open = true
	end
	return gate.Open
end

function TriggerGate.IsOpen(gate: Gate): boolean
	return gate.Open
end

return table.freeze(TriggerGate)
