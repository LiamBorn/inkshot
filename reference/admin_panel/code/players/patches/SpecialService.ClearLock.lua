-- Admin panel 2026-10-08 (players helper, additive; CONTRACT.md §1 wave 2): lifts a combatant's spawn / use
-- lock now (_SetLockedUntil(id, nil): LockedUntil and SpecialLockedUntil cleared). The gauge is left as it
-- is (the lock-end fill only runs for a lock that counts down), so a full gauge is usable at once.
function SpecialService:ClearLock(id: CombatantId)
	self:_SetLockedUntil(id, nil)
end

