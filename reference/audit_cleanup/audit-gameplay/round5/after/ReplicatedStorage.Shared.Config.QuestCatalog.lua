--!strict
--[[
	QuestCatalog — every quest template (reference/quests/PLAN.md §4.2). A quest = a template + a tier: the
	template says what is counted and how the text reads, the tier sets the target (Targets[tier]) and the
	reward (QuestConfig.Rewards[tier], or the template's own Reward). Adding a quest is one entry here.

	Template fields:
	  Category   the 3 quests of a week never share one
	  Source     the event it counts (QuestCatalog.Sources; QuestService turns server events into them)
	  Filter?    extra conditions on the event:
	               Weapon = "$weapon" (one gun the player owns, picked at the draw) or an item id: event.WeaponId
	               SubWeapon = item id: event.SubWeaponId     Headshot = true: event.Headshot
	               MinDistance = studs: event.Distance       Mode = mode id: event.ModeId
	  Requires?  when it may be drawn: Mode = a mode in the rotation, JumpPads = a map with pads in the rotation,
	             Owns = an item id the player owns ("$weapon" templates need an owned gun anyway)
	  Text       "{n}" = the target (thousands commas), "{weapon}" = the gun's display name
	  TextOne?   the text when the target is 1 ("Win a round", not "Win 1 rounds"); required then
	  Targets    tier -> target; a tier left out is never drawn for that tier
	  Weight     relative chance (a "$weapon" template's weight is shared between its guns)
	  Scope?     "Week" (default, adds up all week) or "Round" (must happen in one round; the best round counts)
	  Enabled?   false = never drawn (Swim: no server counter yet)
	The texts avoid the Splatoon terms the 2026-10-09 IP review flagged ("Turf War", "inkling"); "Super Jump" is
	already on screen in the game (PLAN.md §12 Q11).
	Owner: weekly quests build (lead), 2026-10-10.
]]

local Immutable = require(script.Parent.Parent.Core.Immutable) -- (audit 2026-11-13, Round 5, shared#42) deep-frozen

export type Template = {
	Category: string,
	Source: string,
	Filter: { [string]: any }?,
	Requires: { [string]: any }?,
	Text: string,
	TextOne: string?,
	Targets: { [string]: number },
	Weight: number,
	Scope: ("Week" | "Round")?,
	Enabled: boolean?,
	Reward: { Kind: string, Amount: number }?,
}

local QuestCatalog = {}

-- Event sources QuestService produces (PLAN.md §4.4). Live = the moment it happens; RoundEnd = from the
-- player's result row when the round ends (or when they leave it early).
QuestCatalog.Sources = table.freeze({
	Splat = "Live", -- a credited splat (DamageService.Eliminated KillerId)
	Assist = "Live", -- an assist on a splat (EliminationEvent.AssistIds)
	Damage = "Live", -- HP removed from an enemy (DamageService.Damaged), Amount = HP
	Special = "Live", -- a special used (SpecialService.Activated)
	SuperJump = "Live", -- a Super Jump landed (SuperJumpService.Landed)
	FlagCapture = "Live", -- a flag captured (ObjectiveService.ObjectiveEvent FlagCaptured)
	Dominating = "Live", -- a splat that reaches KillRewards' Dominating streak
	DoubleSplat = "Live", -- a splat within QuestConfig.ChainWindow of the killer's previous one
	Revenge = "Live", -- splatting the last enemy who splatted you
	JumpPad = "Live", -- a jump pad launch (MovementValidationService.Launched)
	Swim = "Live", -- studs swum as a squid (no counter yet: Enabled = false)
	RoundPlayed = "RoundEnd",
	Win = "RoundEnd", -- ModeId on the event
	TopFive = "RoundEnd", -- the match-end Showcase's top 5
	Mvp = "RoundEnd",
	Score = "RoundEnd", -- the round's match score, Amount = score
	PositiveRound = "RoundEnd", -- Kills > Deaths
	Turf = "RoundEnd", -- TurfPoints, Amount = points
	Coins = "RoundEnd", -- the round's coin payout (ProgressionService.Granted), Amount = coins
})

QuestCatalog.Templates = Immutable.deepFreeze({ -- (audit 2026-11-13, shared#42) each template too
	-- Splats
	Splats = {
		Category = "Splats",
		Source = "Splat",
		Text = "Splat {n} enemies",
		Targets = { Easy = 15, Medium = 40, Hard = 80 },
		Weight = 3,
	},
	HeadHits = {
		Category = "Splats",
		Source = "Splat",
		Filter = { Headshot = true },
		Text = "Get {n} head-hit splats",
		Targets = { Easy = 5, Medium = 15, Hard = 30 },
		Weight = 2,
	},
	RoundSplats = {
		Category = "Splats",
		Source = "Splat",
		Scope = "Round",
		Text = "Splat {n} enemies in one round",
		Targets = { Medium = 10, Hard = 20 },
		Weight = 1,
	},
	Dominating = {
		Category = "Splats",
		Source = "Dominating",
		Text = "Go Dominating {n} times",
		Targets = { Medium = 2, Hard = 5 },
		Weight = 1,
	},
	DoubleSplats = {
		Category = "Splats",
		Source = "DoubleSplat",
		Text = "Get {n} double splats",
		Targets = { Medium = 3, Hard = 8 },
		Weight = 1,
	},
	Revenge = {
		Category = "Splats",
		Source = "Revenge",
		Text = "Get revenge {n} times",
		Targets = { Easy = 3, Medium = 8 },
		Weight = 1,
	},
	Damage = {
		Category = "Splats",
		Source = "Damage",
		Text = "Deal {n} damage",
		Targets = { Easy = 2500, Medium = 7500, Hard = 15000 },
		Weight = 2,
	},

	-- Weapon
	SplatsWith = {
		Category = "Weapon",
		Source = "Splat",
		Filter = { Weapon = "$weapon" },
		Text = "Splat {n} enemies with the {weapon}",
		Targets = { Easy = 10, Medium = 25, Hard = 50 },
		Weight = 3,
	},
	HeadHitsWith = {
		Category = "Weapon",
		Source = "Splat",
		Filter = { Weapon = "$weapon", Headshot = true },
		Text = "Get {n} head-hit splats with the {weapon}",
		Targets = { Medium = 5, Hard = 12 },
		Weight = 1,
	},
	GrenadeSplats = {
		Category = "Weapon",
		Source = "Splat",
		Filter = { SubWeapon = "InkGrenade" },
		Requires = { Owns = "InkGrenade" },
		Text = "Splat {n} enemies with grenades",
		Targets = { Medium = 5, Hard = 12 },
		Weight = 1,
	},
	LongShots = {
		Category = "Weapon",
		Source = "Splat",
		Filter = { MinDistance = 40 },
		Text = "Splat {n} enemies from 40+ studs away",
		Targets = { Medium = 5, Hard = 15 },
		Weight = 1,
	},

	-- Teamwork
	Assists = {
		Category = "Teamwork",
		Source = "Assist",
		Text = "Get {n} assists",
		Targets = { Easy = 8, Medium = 20, Hard = 40 },
		Weight = 2,
	},
	SuperJumps = {
		Category = "Teamwork",
		Source = "SuperJump",
		Text = "Super Jump to a teammate {n} times",
		Targets = { Easy = 3, Medium = 8 },
		Weight = 1,
	},
	Specials = {
		Category = "Teamwork",
		Source = "Special",
		Text = "Use your special {n} times",
		Targets = { Easy = 5, Medium = 15, Hard = 30 },
		Weight = 2,
	},

	-- Objective (only while the mode is in the rotation)
	FlagCaptures = {
		Category = "Objective",
		Source = "FlagCapture",
		Requires = { Mode = "CaptureTheFlag" },
		Text = "Capture {n} flags",
		Targets = { Medium = 2, Hard = 5 },
		Weight = 1,
	},
	CtfWins = {
		Category = "Objective",
		Source = "Win",
		Filter = { Mode = "CaptureTheFlag" },
		Requires = { Mode = "CaptureTheFlag" },
		Text = "Win {n} Capture the Flag rounds",
		TextOne = "Win a Capture the Flag round",
		Targets = { Easy = 1, Medium = 3 },
		Weight = 1,
	},
	TdmWins = {
		Category = "Objective",
		Source = "Win",
		Filter = { Mode = "TeamDeathmatch" },
		Requires = { Mode = "TeamDeathmatch" },
		Text = "Win {n} Team Deathmatch rounds",
		TextOne = "Win a Team Deathmatch round",
		Targets = { Easy = 1, Medium = 3 },
		Weight = 1,
	},

	-- Paint
	Turf = {
		Category = "Paint",
		Source = "Turf",
		Text = "Ink {n}p of turf",
		Targets = { Easy = 1000, Medium = 3000, Hard = 6000 },
		Weight = 2,
	},

	-- Match
	Rounds = {
		Category = "Match",
		Source = "RoundPlayed",
		Text = "Play {n} rounds",
		Targets = { Easy = 2, Medium = 5, Hard = 10 },
		Weight = 2,
	},
	Wins = {
		Category = "Match",
		Source = "Win",
		Text = "Win {n} rounds",
		TextOne = "Win a round",
		Targets = { Easy = 1, Medium = 3, Hard = 6 },
		Weight = 2,
	},
	TopFive = {
		Category = "Match",
		Source = "TopFive",
		Text = "Finish in the top 5 {n} times",
		Targets = { Medium = 2, Hard = 5 },
		Weight = 1,
	},
	Mvp = {
		Category = "Match",
		Source = "Mvp",
		Text = "Be the MVP of a round",
		Targets = { Hard = 1 },
		Weight = 1,
	},
	RoundScore = {
		Category = "Match",
		Source = "Score",
		Scope = "Round",
		Text = "Score {n} points in one round",
		Targets = { Medium = 1500, Hard = 3000 },
		Weight = 1,
	},
	PositiveRounds = {
		Category = "Match",
		Source = "PositiveRound",
		Text = "Splat more than you're splatted in {n} rounds",
		Targets = { Medium = 3, Hard = 6 },
		Weight = 1,
	},
	CoinsEarned = {
		Category = "Match",
		Source = "Coins",
		Text = "Earn {n} coins from rounds",
		Targets = { Easy = 500, Medium = 1500, Hard = 3000 },
		Weight = 1,
	},

	-- Movement
	JumpPads = {
		Category = "Movement",
		Source = "JumpPad",
		Requires = { JumpPads = true },
		Text = "Bounce off a jump pad {n} times",
		Targets = { Easy = 10, Medium = 25 },
		Weight = 1,
	},
	Swim = {
		Category = "Movement",
		Source = "Swim",
		Text = "Swim {n} studs as a squid",
		Targets = { Easy = 1000, Medium = 3000 },
		Weight = 1,
		Enabled = false, -- PLAN.md §4.2 #27: optional, no server counter yet
	},
} :: { [string]: Template })

-- Template ids in a fixed (sorted) order, so draws are deterministic.
local ids: { string } = {}
for id in QuestCatalog.Templates do
	table.insert(ids, id)
end
table.sort(ids)
QuestCatalog.Ids = table.freeze(ids)

return Immutable.deepFreeze(QuestCatalog)
