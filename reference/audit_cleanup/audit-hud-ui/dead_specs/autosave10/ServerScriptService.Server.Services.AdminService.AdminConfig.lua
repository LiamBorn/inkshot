--!strict
--[[
	AdminConfig — the admin UserId list and the admin panel's limits. Server only (it lives under
	ServerScriptService, so no client ever sees the list; SecurityConfig.DebugCommands.AdminUserIds
	stays empty because SecurityConfig replicates).
	Owner: server helper, admin panel 2026-10-08. Contract: reference/admin_panel/CONTRACT.md §4.1.

	* Admins: the ONLY way to be an admin. One role, every command. The two UserIds were given by the
	  user on 2026-10-08. An empty list means nobody (every command refused, Studio included).
	  A change takes effect on servers started after the update.
	* Limits:
	    MaxCoins / MaxXp   the most one `give` may grant
	    ResultLines        the most lines one result shows
	    AuditSize          the audit buffer keeps the last N actions on this server
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Immutable = require(ReplicatedStorage.Shared.Core.Immutable)

export type Limits = {
	MaxCoins: number,
	MaxXp: number,
	ResultLines: number,
	AuditSize: number,
}

export type Config = {
	Admins: { number },
	Limits: Limits,
}

local AdminConfig: Config = {
	Admins = {
		2353469988,
		68666864,
	},
	Limits = {
		MaxCoins = 1e6,
		MaxXp = 1e6,
		ResultLines = 8,
		AuditSize = 200,
	},
}

return Immutable.deepFreeze(AdminConfig)
