--!strict
--[[
	Types/Match — match lifecycle and the Mode contract.

	MatchService knows how to RUN a match; it never knows a mode's win rules. Every mode is a
	ModeDefinition module in Server/Modes that talks to the match only through MatchContext.
	"Player" in callback names means any combatant (human or bot).
	Owner: Chat 00 (frozen contract). Behaviour spec: Documentation/MODE_API.md.
]]

local Core = require(script.Parent.Core)
local Paint = require(script.Parent.Paint)
local Combat = require(script.Parent.Combat)

type Combatant = Core.Combatant
type CombatantId = Core.CombatantId
type TeamId = Core.TeamId
type TurfCoverage = Paint.TurfCoverage
type EliminationEvent = Combat.EliminationEvent
type WeaponId = Combat.WeaponId

export type MatchPhase = "Waiting" | "Lobby" | "Loading" | "Intro" | "Playing" | "FinalPhase" | "Ended" | "Results" | "Resetting"

export type TeamType = "Teams" | "FreeForAll"

export type RespawnRules = {
	Enabled: boolean,
	Delay: number, -- seconds from elimination to respawn
	SpawnProtection: number, -- seconds of SpawnProtected after spawning
	SuperJumpOnRespawn: boolean, -- respawned players may Super Jump from the spawn pad
}

export type SpawnRules = {
	Strategy: "TeamBase" | "Dispersed" | "FarthestFromEnemies",
	DropHeight: number, -- studs above the spawn point
}

export type WeaponRules = {
	Mode: "Loadout" | "Fixed" | "Progression", -- Progression = Gun Game ladder driven by the mode
	FixedWeaponId: WeaponId?,
	AllowedWeapons: { WeaponId }?, -- nil = all
	AllowSubWeapons: boolean,
	AllowSpecials: boolean,
}

export type BotDifficulty = "Chill" | "Fresh" | "Fierce" -- INKWAVE difficulty names

-- Per-match overrides (custom lobbies, playlists). nil fields fall back to the ModeDefinition.
export type MatchSettings = {
	ModeId: string,
	MapId: string,
	Duration: number?,
	ScoreLimit: number?,
	TeamSize: number?, -- players per team when a mode supports several sizes (Duels 1v1 / 2v2)
	BotFill: boolean?,
	BotDifficulty: string?, -- a BotDifficulty name; ModeService:ResolveSettings rejects anything else
	FriendlyFire: boolean?,
	TimeOfDay: ("Day" | "Dusk")?,
	WeaponRestrictions: { WeaponId }?,
	SpecialsEnabled: boolean?,
	TeamAssignments: { [number]: TeamId }?, -- UserId -> TeamId for custom matches
	Ranked: boolean?,
	-- (Chat 09B, additive) true = the match grants no XP/currency/stats (tests, practice); default false.
	NoRewards: boolean?,
	-- (Chat 24B, additive, security L1) who started the match: "Queue" (matchmaking, the lobby rotation),
	-- "Custom" (a custom lobby: no rewards) or "Test". Set by server code only, never from a client
	-- payload; nil = "Queue". MatchService keeps it beside the resolved settings (GetMatchSource).
	Source: MatchSource?,
	-- (Chat 24B, additive, security L2) a custom match's players (UserIds): no other player on the server
	-- is pulled into it (bots still join). Server bookkeeping like Source; nil = everyone.
	RosterUserIds: { number }?,
}

export type MatchSource = "Queue" | "Custom" | "Test"

export type WinnerResult = {
	Kind: "Team" | "Combatant" | "Draw",
	TeamId: TeamId?,
	CombatantId: CombatantId?,
	Reason: string, -- human-readable ("Most turf", "Score limit", "Time", ...)
}

export type CombatantResult = {
	CombatantId: CombatantId,
	TeamId: TeamId,
	Score: number,
	Kills: number,
	Deaths: number,
	Assists: number,
	TurfPoints: number,
	Medals: { string },
	-- (wave H, Chat 31, additive; MatchService fills them on every row) the combatant's display name and
	-- whose avatar it wore (thumbnails), so a row stays readable after its record is gone, and Left: true
	-- for a player who left the server before the match ended (the row keeps its stats; WAVE_H §3), else false.
	DisplayName: string?,
	AvatarUserId: number?,
	Left: boolean?,
	-- (Chat 49, additive; MatchService fills them on every row) the seconds of the round's play time (Playing /
	-- FinalPhase / overtime; not Loading / Intro / Ended / Results; dead time counts) this combatant spent in the
	-- round, from its deploy (AddParticipant) or the start of play to the round's end or its leave, and that time
	-- as a share 0..1 of MatchResults.DurationPlayed (1 = the whole round). ProgressionService multiplies the
	-- win / loss / draw base of the reward by it; nil = the whole round (results from older producers).
	PlayedSeconds: number?,
	Participation: number?,
	-- (2026-10-07, Gameplay Polishing, additive; MatchService fills them on every row) the combatant's splats whose
	-- finishing hit was a head hit, and its "Dominating" streaks (Shared/Modes/KillRewards); the reward adds their
	-- coins
	Headshots: number?,
	Dominations: number?,
	-- (weapon showroom, 2026-10-08, additive) splats per weapon item id this round; ProgressionService adds them
	-- to the profile's WeaponKills
	WeaponKills: { [string]: number }?,
}

export type TeamResult = {
	TeamId: TeamId,
	Score: number,
	TurfFraction: number?, -- 0..1 of scoreable turf (turf modes)
}

export type MatchResults = {
	MatchId: string,
	ModeId: string,
	MapId: string,
	DurationPlayed: number,
	Winner: WinnerResult,
	Teams: { TeamResult },
	Combatants: { CombatantResult },
	ModeData: { [string]: any }?,
	Source: MatchSource?, -- (Chat 24B, additive, security L1) the match's MatchSettings.Source ("Queue" when nil)
}

-- Generic objective event forwarded to the mode (flag taken, dropped, returned, captured, ...).
export type ObjectiveEvent = {
	ObjectiveId: string,
	Kind: string,
	CombatantId: CombatantId?,
	TeamId: TeamId?,
	Position: Vector3?,
	Data: { [string]: any }?,
}

--[[
	What a mode may see and do. Implemented by MatchService (Chat 09).
]]
export type MatchContext = {
	MatchId: string,
	ModeId: string,
	MapId: string,
	Settings: MatchSettings,
	State: any, -- the table returned by ModeDefinition.CreateState; owned by the mode

	GetPhase: (self: MatchContext) -> MatchPhase,
	GetElapsed: (self: MatchContext) -> number,
	GetTimeRemaining: (self: MatchContext) -> number,
	IsOvertime: (self: MatchContext) -> boolean,

	GetCombatants: (self: MatchContext) -> { Combatant },
	GetCombatant: (self: MatchContext, id: CombatantId) -> Combatant?,
	GetTeamCombatants: (self: MatchContext, teamId: TeamId) -> { Combatant },
	-- (Chat 09B, additive) true while `id` is on this match's roster (departed combatants are not).
	IsParticipant: (self: MatchContext, id: CombatantId) -> boolean,

	GetTeamScore: (self: MatchContext, teamId: TeamId) -> number,
	SetTeamScore: (self: MatchContext, teamId: TeamId, score: number) -> (),
	AddTeamScore: (self: MatchContext, teamId: TeamId, delta: number) -> (),
	GetCombatantScore: (self: MatchContext, id: CombatantId) -> number,
	SetCombatantScore: (self: MatchContext, id: CombatantId, score: number) -> (),
	AddCombatantScore: (self: MatchContext, id: CombatantId, delta: number) -> (),
	GetStat: (self: MatchContext, id: CombatantId, stat: "Kills" | "Deaths" | "Assists" | "TurfPoints") -> number,

	GetTurfCoverage: (self: MatchContext) -> TurfCoverage,

	RequestEnd: (self: MatchContext, reason: string) -> (),
	SetRespawnEnabled: (self: MatchContext, enabled: boolean) -> (),
	-- (Chat 09B, additive) respawns a roster member now at the mode's spawn rules (full health,
	-- spawn protection), also while respawns are disabled; false outside the live phases.
	RespawnCombatant: (self: MatchContext, id: CombatantId) -> boolean,
	SetCombatantWeapon: (self: MatchContext, id: CombatantId, weaponId: WeaponId) -> boolean,
	Announce: (self: MatchContext, kind: string, data: { [string]: any }?) -> (),
}

--[[
	The Mode contract. Every mode module returns one of these (validated by ModeService).
]]
export type ModeDefinition = {
	Id: string,
	DisplayName: string,
	Description: string,
	TeamType: TeamType,
	TeamCount: number, -- 2 for team modes, 0 for free-for-all
	MinPlayers: number,
	MaxPlayers: number,
	Duration: number, -- seconds (default; MatchSettings may override)
	ScoreLimit: number?, -- nil = no score limit
	FinalPhaseDuration: number, -- seconds of FinalPhase at the end of Playing (e.g. 10)
	AllowOvertime: boolean,
	HideScoreDuringMatch: boolean, -- Turf War hides the percentages until judging
	RespawnRules: RespawnRules,
	SpawnRules: SpawnRules,
	WeaponRules: WeaponRules,
	UsesTurf: boolean, -- turf coverage decides or influences scoring
	UsesObjectives: boolean,

	CreateState: (ctx: MatchContext) -> any,
	OnMatchStarted: (ctx: MatchContext) -> (),
	OnPlayerJoined: (ctx: MatchContext, combatant: Combatant) -> (),
	OnPlayerLeft: (ctx: MatchContext, combatant: Combatant) -> (),
	OnPlayerKilled: (ctx: MatchContext, event: EliminationEvent) -> (),
	OnPlayerRespawned: (ctx: MatchContext, combatant: Combatant) -> (),
	OnObjectiveEvent: (ctx: MatchContext, event: ObjectiveEvent) -> (),
	Update: (ctx: MatchContext, dt: number) -> (),
	-- Return a reason string to end the match early (score limit, all objectives), else nil.
	CheckEndCondition: (ctx: MatchContext) -> string?,
	-- Called when time expires; true = enter overtime instead of ending.
	ShouldEnterOvertime: (ctx: MatchContext) -> boolean,
	DetermineWinner: (ctx: MatchContext) -> WinnerResult,
	BuildResults: (ctx: MatchContext, winner: WinnerResult) -> MatchResults,
}

return {}
