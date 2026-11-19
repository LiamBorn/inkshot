--!strict
--[[
	AttackBreak — (2026-11-07, user request for FFA on Testing Map: "a 3 second force field so they can't get spawn
	killed"; the user's pick the same day: firing ends it) In a mode whose RespawnRules.ProtectionEndsOnAttack is true
	(FreeForAllMode), a combatant that attacks while SpawnProtected loses the protection at once, so nobody can spawn
	next to a player and shoot them while they cannot be hit back. Attacks: an accepted shot (WeaponService
	.ShotResolved), a quick-melee swing (WeaponService.MeleeSwung), a thrown bomb (BombService.BombEvent, Kind
	"Thrown"), a special (SpecialService.Activated). Every other mode keeps its full SpawnProtection.

	  AttackBreak.Handle(hooks, id) -> boolean      ends id's protection when the mode asks for it (true = it did)
	  AttackBreak.Connect(hooks, sources) -> { RBXScriptConnection-like }   RespawnService:Start wires the live signals

	Pure: the hooks and signals are passed in (specs drive it with fakes).
	Notes: reference/ffa_testing_map/CHANGES.md.
]]

export type Hooks = {
	Enabled: () -> boolean, -- the running match's RespawnRules.ProtectionEndsOnAttack
	IsProtected: (id: number) -> boolean,
	Unprotect: (id: number) -> (),
}

export type Sources = {
	ShotResolved: any?, -- Signal<CombatantId, WeaponFireRequest>
	MeleeSwung: any?, -- Signal<CombatantId>
	BombEvent: any?, -- Signal<{ Kind: string, OwnerId: CombatantId, ... }>
	SpecialActivated: any?, -- Signal<CombatantId, string>
}

local AttackBreak = {}

local function isId(value: any): boolean
	return type(value) == "number" and value == value and value % 1 == 0 and value > 0 and value < math.huge
end

-- Ends `id`'s SpawnProtected when the running mode asks for it; true when it did.
function AttackBreak.Handle(hooks: Hooks, id: any): boolean
	if not isId(id) or not hooks.Enabled() or not hooks.IsProtected(id) then
		return false
	end
	hooks.Unprotect(id)
	return true
end

-- Connects the attack signals that exist in `sources`; returns the connections.
function AttackBreak.Connect(hooks: Hooks, sources: Sources): { any }
	local connections: { any } = {}
	local function on(signal: any, handler: (...any) -> ())
		if type(signal) == "table" and type(signal.Connect) == "function" then
			table.insert(connections, signal:Connect(handler))
		end
	end
	local function byId(id: any)
		AttackBreak.Handle(hooks, id)
	end
	on(sources.ShotResolved, byId)
	on(sources.MeleeSwung, byId)
	on(sources.SpecialActivated, byId)
	on(sources.BombEvent, function(payload: any)
		if type(payload) == "table" and payload.Kind == "Thrown" then
			AttackBreak.Handle(hooks, payload.OwnerId)
		end
	end)
	return connections
end

return AttackBreak
