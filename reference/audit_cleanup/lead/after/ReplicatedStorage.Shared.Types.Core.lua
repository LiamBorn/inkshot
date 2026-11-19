--!strict
--[[
	Types/Core — contract types shared by every subsystem.

	Owner: Chat 00 (frozen contract). Changing anything here is a cross-system API change:
	document the request in your handoff; only the integrator edits this file.
	Reference: Documentation/CONTRACTS.md
]]

------------------------------------------------------------------------------------------------
-- Lifecycle (Documentation/ARCHITECTURE.md §4)
------------------------------------------------------------------------------------------------

--[[
	A Service (server) or Controller (client) is a ModuleScript that returns a table of this shape.
	Name must equal the ModuleScript name. Init/Start must not yield. Stop may yield briefly.
]]
export type LifecycleUnit = {
	Name: string,
	Dependencies: { string }?,
	Init: ((self: any) -> ())?,
	Start: ((self: any) -> ())?,
	Stop: ((self: any) -> ())?,
}

------------------------------------------------------------------------------------------------
-- Signals and cleanup (implemented in Shared/Utilities by Chat 01)
------------------------------------------------------------------------------------------------

export type Connection = {
	Connected: boolean,
	Disconnect: (self: Connection) -> (),
}

--[[
	Every service/controller event is a Signal. Handlers run in call order; a handler error is
	reported but never stops the other handlers. Fire does not yield.
]]
export type Signal<T...> = {
	Connect: (self: Signal<T...>, callback: (T...) -> ()) -> Connection,
	Once: (self: Signal<T...>, callback: (T...) -> ()) -> Connection,
	Wait: (self: Signal<T...>) -> T...,
	Fire: (self: Signal<T...>, T...) -> (),
	DisconnectAll: (self: Signal<T...>) -> (),
	Destroy: (self: Signal<T...>) -> (),
}

export type MaidTask = (() -> ()) | RBXScriptConnection | Connection | Instance | thread | { Destroy: (self: any) -> () }

export type Maid = {
	Add: <T>(self: Maid, task: T) -> T,
	-- Named slots (2026-11-12, audit clean-up): Set cleans the slot's previous task; Remove empties a slot.
	Set: <T>(self: Maid, key: string, task: T?) -> T?,
	Remove: (self: Maid, key: string) -> (),
	Get: (self: Maid, key: string) -> any,
	Cleanup: (self: Maid) -> (),
	Destroy: (self: Maid) -> (),
}

------------------------------------------------------------------------------------------------
-- Identity (Documentation/ARCHITECTURE.md §7)
------------------------------------------------------------------------------------------------

-- Server-assigned, unique for the lifetime of a server, never reused. Players AND bots have one.
export type CombatantId = number

-- 0 = none/neutral, 1 = Alpha, 2 = Bravo (Config/TeamConfig). Free-for-all combatants use 0.
export type TeamId = number

-- Gameplay paint ownership, 0..255. 0 = neutral. Team modes: equals the TeamId.
-- Free-for-all: a per-match slot assigned by TeamService. Never derived from visuals.
export type PaintOwnerId = number

export type CombatantKind = "Player" | "Bot"

--[[
	The server-side view of anyone who can fight: a human Player or a bot.
	CharacterService owns the registry and is the only writer of these fields.
	Clients read the replicated `Record` (ReplicatedStorage.Combatants.<Id>) attributes instead;
	see Types/Keys.Attributes.Combatant for the attribute names.
]]
export type Combatant = {
	Id: CombatantId,
	Kind: CombatantKind,
	Player: Player?,
	Name: string,
	DisplayName: string,
	TeamId: TeamId,
	PaintOwnerId: PaintOwnerId,
	Character: Model?,
	Record: Folder,
}

-- Seconds on the shared clock: workspace:GetServerTimeNow() (server and client agree).
export type ServerTime = number

return {}
