-- Admin panel 2026-10-08 (players helper, additive; CONTRACT.md §1 wave 2): fills every slot's magazine.
-- Each slot goes through _SetAmmo(id, math.huge, slot): math.huge clamps to that magazine's size, a running
-- reload of the slot is cancelled, and the state is published at once. Slots without a magazine are left
-- alone; ink is CharacterService's (AddInk). False when the combatant has no arsenal.
function WeaponService:RefillAmmo(combatantId: CombatantId): boolean
	if type(combatantId) ~= "number" then
		error("WeaponService:RefillAmmo: combatantId must be a CombatantId", 2)
	end
	local record = recordFor(combatantId)
	if record == nil or record.Arsenal == nil then
		return false
	end
	for index = 1, WeaponSlots.Count do
		self:_SetAmmo(combatantId, math.huge, index)
	end
	return true
end

