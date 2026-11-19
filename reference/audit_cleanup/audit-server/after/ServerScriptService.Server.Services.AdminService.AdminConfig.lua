--!strict
--[[
	AdminConfig — the admin UserId list and the admin panel's limits. Server only (it lives under
	ServerScriptService, so no client ever sees the list; SecurityConfig.DebugCommands.AdminUserIds
	stays empty because SecurityConfig replicates).
	Owner: server helper, admin panel 2026-10-08. Contract: reference/admin_panel/CONTRACT.md §4.1.

	* Admins: the ONLY way to be an admin. The two UserIds were given by the user on 2026-10-08. An
	  empty list means nobody (every command refused, Studio included). A change takes effect on
	  servers started after the update.
	* (audit 2026-11-13, decision 5; server_meta#13) Roles: what each admin may run (AdminService.Roles).
	  To add a helper, put the UserId in Admins AND in Members with its role.
	    Members       UserId -> role. Both developers are Owner: every command, exactly as before.
	    DefaultRole   the role of an admin missing from Members (Helper, the least)
	    Roles         Owner = { All = true }; any other role lists its capabilities (Can)
	    Capabilities  command -> the capability it needs; a command not listed needs the one named after
	                  its Group (Movement, Players, Match, Data, Moderation, Tools), so a new Data or
	                  Moderation command is Owner-only until it is listed here
	    EconomyDaily  what a role that isn't Owner may hand out per day with its Economy commands (they
	                  also ask it to confirm); counted per admin in each server's memory, from UTC midnight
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

export type Role = { All: boolean?, Can: { string }? } -- (audit 2026-11-13, decision 5)

export type Config = {
	Admins: { number },
	Members: { [number]: string }, -- (audit 2026-11-13, decision 5) roles
	DefaultRole: string,
	Roles: { [string]: Role },
	Capabilities: { [string]: string },
	EconomyDaily: { [string]: number },
	Limits: Limits,
}

local AdminConfig: Config = {
	Admins = {
		2353469988,
		68666864,
	},
	-- (audit 2026-11-13, decision 5) both developers are Owner: unrestricted, so nothing changes for them
	Members = {
		[2353469988] = "Owner",
		[68666864] = "Owner",
	},
	DefaultRole = "Helper",
	Roles = {
		Owner = { All = true },
		Moderator = { Can = { "Movement", "Players", "Match", "Tools", "ViewData", "Kick", "Ban", "Economy" } },
		Helper = { Can = { "Tools", "ViewData" } },
	},
	Capabilities = {
		-- Economy: a role that isn't Owner confirms these and has daily totals on them (EconomyDaily)
		give = "Economy",
		setlevel = "Economy",
		crate = "Economy",
		item = "Economy",
		title = "Economy",
		quest = "Economy",
		questweek = "Economy",
		missions = "Economy",
		opencrate = "Economy",
		craterig = "Economy",
		stats = "ViewData",
		quests = "ViewData",
		resetdata = "ResetData",
		kick = "Kick",
		ban = "Ban",
		unban = "Ban",
		shutdown = "Shutdown",
	},
	-- the most per admin per UTC day (this server's memory), for a role that isn't Owner
	EconomyDaily = {
		Coins = 100000,
		Xp = 100000, -- give's XP and missions' season-track XP
		Crates = 50,
		Items = 50,
		Levels = 20, -- players whose level is set
		Quests = 20, -- quest / questweek / missions changes
	},
	Limits = {
		MaxCoins = 1e6,
		MaxXp = 1e6,
		ResultLines = 8,
		AuditSize = 200,
	},
}

return Immutable.deepFreeze(AdminConfig)
