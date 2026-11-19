--!strict
--[[
	AdminProtocol: the admin panel's shared constants (wire names, payload limits, Player attribute names).
	Owner: shared helper, admin panel 2026-10-08. CONTRACT.md §2.

	Pure data, frozen with Immutable.deepFreeze. Requiring it has no side effects.
	  * CommandPrefix: DebugCommand.Command = CommandPrefix .. definition.Name (exact names only).
	  * CatalogCommand: internal request the client fires to pull its catalog (Notify AdminCatalog).
	  * Notify: the three Notify Kinds the server sends.
	  * Attributes: the Player attributes, the same strings as Keys.PlayerAttributes (server-written).
	  * MaxArgs / MaxArgBytes: the DebugCommand schema (≤ 8 args; strings ≤ 64 bytes, valid UTF-8).
	  * MaxTargets: the most targets a Players / Player argument may resolve to.
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

export type Protocol = {
	Version: number,
	CommandPrefix: string,
	CatalogCommand: string,
	Notify: { Catalog: string, Result: string, Announcement: string },
	Attributes: { IsAdmin: string, Fly: string, Frozen: string },
	MaxArgs: number,
	MaxArgBytes: number,
	MaxTargets: number,
}

local AdminProtocol: Protocol = {
	Version = 1,
	CommandPrefix = "Admin.",
	CatalogCommand = "Admin.catalog",
	Notify = { Catalog = "AdminCatalog", Result = "AdminResult", Announcement = "AdminAnnouncement" },
	Attributes = { IsAdmin = "IsAdmin", Fly = "AdminFly", Frozen = "AdminFrozen" },
	MaxArgs = 8,
	MaxArgBytes = 64,
	MaxTargets = 50,
}

return Immutable.deepFreeze(AdminProtocol)
