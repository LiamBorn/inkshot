--!strict
--[[
	ProgressionConfig — XP, levels and currency earned from server match results.

	XP (INKWAVE @ 53b9aa3, PROGRESSION in src/config.js; Reference/INKWAVE_Systems.md §4.4):
	  gained = (win ? 1200 : 500) + 1 per turf point + 40 per splat, rounded.
	  Level-up threshold from level L to L+1 = 800 + 350 * L; leftover XP carries over; start level 1.
	Our decisions: an exact draw earns half the win base (GAMEPLAY.md Q2); matches that end with a
	"no contest" reason (e.g. a mode error) earn the participation (loss) base; (Chat 49) the base is
	scaled by the share of the round the player played, with a floor (Participation below). Currency is
	ours (INKWAVE has none). Progression never changes competitive values (HP, damage, ink, speed).

	Shared so the client can draw XP bars across several level-ups with the same curve the server
	uses (XpToNextLevel).
	Owner: Chat 20.
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

export type XpRates = {
	Win: number,
	Loss: number,
	DrawFactor: number, -- fraction of Win granted on a draw
	PerTurfPoint: number,
	PerSplat: number,
	PerAssist: number,
	PerMedal: number,
}

export type CurrencyRates = {
	Win: number,
	Loss: number,
	DrawFactor: number,
	PerTurfPoint: number,
	PerSplat: number,
	PerAssist: number,
	PerMedal: number,
	PerLevelUp: number,
	-- (2026-10-07, Gameplay Polishing) kill bonuses (Shared/Modes/KillRewards): a splat whose finishing hit was a
	-- head hit, and the splat that brings the killer's streak to KillBonuses.DominatingStreak
	PerHeadshot: number,
	PerDominating: number,
}

-- Partial per-mode overrides (keys of XpRates / CurrencyRates).
export type RateOverride = {
	Xp: { [string]: number }?,
	Currency: { [string]: number }?,
}

local LEVEL = {
	Start = 1,
	Max = 100,
	ThresholdBase = 800,
	ThresholdPerLevel = 350,
}

-- XP needed to advance from `level` to `level + 1` (INKWAVE PROGRESSION.xpForLevel).
local function xpToNextLevel(level: number): number
	local clamped = math.clamp(math.floor(level), LEVEL.Start, LEVEL.Max)
	return LEVEL.ThresholdBase + LEVEL.ThresholdPerLevel * clamped
end

local XP: XpRates = {
	Win = 1200,
	Loss = 500,
	DrawFactor = 0.5,
	PerTurfPoint = 1,
	PerSplat = 40,
	PerAssist = 0,
	PerMedal = 0,
}

local CURRENCY: CurrencyRates = {
	Win = 200,
	Loss = 80,
	DrawFactor = 0.5,
	PerTurfPoint = 0.05,
	PerSplat = 5,
	PerAssist = 3, -- (2026-10-08, user request: coins for "Assisting") per assist (DamageModel AssistIds)
	PerMedal = 20,
	PerLevelUp = 150,
	PerHeadshot = 3,
	PerDominating = 5,
}

local MODE_OVERRIDES: { [string]: RateOverride } = {
	-- Example for Zone Control (INKWAVE HEAD: turf x0.6): ZoneControl = { Xp = { PerTurfPoint = 0.6 } },
}

return Immutable.deepFreeze({
	Level = LEVEL,
	Xp = XP,
	Currency = CURRENCY,
	CurrencyMax = 1000000000,

	-- (2026-10-07, Gameplay Polishing) "Dominating!": the splat that makes the killer's streak (splats in a row
	-- without being splatted) reach this count earns Currency.PerDominating (once per streak)
	KillBonuses = {
		DominatingStreak = 3,
	},
	TotalXpMax = 1000000000000,

	-- Sanity caps on the per-match numbers MatchService reports (defence against upstream bugs).
	MatchStatCaps = {
		TurfPoints = 20000,
		Kills = 200,
		Deaths = 200,
		Assists = 200,
		Headshots = 200,
		Dominations = 200,
		Medals = 16,
		MedalIdLength = 32,
	},

	-- WinnerResult.Reason values that make a match a "no contest" (participation base for everyone).
	NoContestReasons = { "Error" },

	--[[
		(Chat 49) Rewards scaled by time played (owner request 2026-10-05; SECURITY.md §10: pressing SPAWN in the
		last second paid the full win). The BASE part of a reward (Win / Loss / Draw / no-contest XP and coins) is
		multiplied by the share of the round's play time the player spent in it (CombatantResult.Participation,
		MatchService: from the deploy to the round's end or the leave, dead time included, overtime included,
		Loading / Intro / Ended / Results excluded). Per-action parts (turf points, splats, assists, medals) and the
		level-up bonus stay as earned. A player who was in the whole round gets the full base.
		Floor (no last-second farming): a partial round below MinShare of the round's play time OR below MinSeconds
		of play pays no base at all, only what was earned.
	]]
	Participation = {
		MinShare = 0.1, -- under 10 % of the round's play time: no base (a 10-minute round: under 1 minute)
		MinSeconds = 30, -- under 30 s of play: no base (short rounds, e.g. an early score-limit end)
	},

	ModeOverrides = MODE_OVERRIDES,

	-- Rewarded MatchIds remembered per profile so a result is never granted twice.
	RecentMatchMemory = 20,
	MatchIdMaxLength = 128,

	-- (Chat 27B) Finished-match summaries kept per profile for the PROFILE screen
	-- (ProfileView.RecentMatches, newest first; profile schema v2).
	RecentMatchesKept = 10,

	-- Distinct medal ids counted per profile (lifetime medal counts).
	MaxMedalKinds = 64,

	XpToNextLevel = xpToNextLevel,
})
