--!strict
--[[
	SocialSchemas — the Net.Server.SetValidator schemas (Shared/Networking/Schema, Chat 01) for every
	client message the social services own. Shapes follow Types/Net exactly (closed tables: unknown
	fields are rejected), plus the requested CustomLobbyActionRequest extension ("Join" / "Leave" /
	"Kick" actions and an optional `Code`, see Documentation/handoffs/21-matchmaking.md).
	A payload that fails here never reaches the handler; Net reports it as "Net.Schema". Handlers
	then check game state (leader/host, membership, limits) and re-validate defensively.
	Owner: Chat 21.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local Schema = require(ReplicatedStorage.Shared.Networking.Schema)

-- Largest exactly representable integer; Studio test players use negative UserIds.
local MAX_SAFE_INTEGER = 9007199254740992

local USER_ID = Schema.number({ integer = true, min = -MAX_SAFE_INTEGER, max = MAX_SAFE_INTEGER })
local ID = Schema.string({ minLength = 1, maxLength = QueueConfig.Custom.MaxIdLength })

local MATCH_SETTINGS = Schema.table({
	ModeId = ID,
	MapId = ID,
	Duration = Schema.optional(Schema.number()),
	ScoreLimit = Schema.optional(Schema.number()),
	BotFill = Schema.optional(Schema.boolean()),
	BotDifficulty = Schema.optional(Schema.string({ oneOf = QueueConfig.BotDifficulties })),
	FriendlyFire = Schema.optional(Schema.boolean()),
	TimeOfDay = Schema.optional(Schema.string({ oneOf = { "Day", "Dusk" } })),
	WeaponRestrictions = Schema.optional(Schema.array(ID, { maxLength = QueueConfig.Custom.MaxWeaponRestrictions })),
	SpecialsEnabled = Schema.optional(Schema.boolean()),
	-- TeamAssignments is deliberately absent: teams come from AssignTeam, never from a client.
	Ranked = Schema.optional(Schema.boolean()), -- only false is honoured (customs are never ranked)
})

return table.freeze({
	-- RequestPartyAction (Types/Net.PartyActionRequest)
	PartyAction = Schema.table({
		Action = Schema.string({ oneOf = { "Create", "Invite", "Accept", "Decline", "Leave", "Kick", "Promote", "GameInvite", "Device" } }),
		TargetUserId = Schema.optional(USER_ID),
		PartyId = Schema.optional(ID),
		-- (2026-11-17, Party Invite D9) "Device": the sender's platform for the party screen's icons (cosmetic, self-reported;
		-- PartyService sets the Player attribute Device and never passes it to PartyCore)
		Device = Schema.optional(Schema.string({ oneOf = { "PC", "Console", "Mobile" } })),
	}),

	-- RequestSetReady (Types/Net.SetReadyRequest)
	SetReady = Schema.table({ Ready = Schema.boolean() }),

	-- RequestJoinQueue (Types/Net.JoinQueueRequest)
	JoinQueue = Schema.table({ QueueId = ID }),

	-- RequestLeaveQueue (Types/Net.ClientReady: an empty table, optionally with ClientVersion)
	LeaveQueue = Schema.table({ ClientVersion = Schema.optional(Schema.string({ maxLength = 32 })) }),

	-- Types/Match.MatchSettings as a host may send it
	MatchSettings = MATCH_SETTINGS,

	-- RequestCustomLobbyAction (Types/Net.CustomLobbyActionRequest + requested Join/Leave/Kick/Code)
	CustomLobbyAction = Schema.table({
		Action = Schema.string({
			oneOf = { "Create", "UpdateSettings", "AssignTeam", "Start", "Close", "Join", "Leave", "Kick" },
		}),
		Settings = Schema.optional(MATCH_SETTINGS),
		TargetUserId = Schema.optional(USER_ID),
		TeamId = Schema.optional(Schema.number({ integer = true, min = 0, max = 8 })),
		Code = Schema.optional(Schema.string({ minLength = 1, maxLength = 32 })),
	}),
})
