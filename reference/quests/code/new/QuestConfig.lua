--!strict
--[[
	QuestConfig — weekly quests (reference/quests/PLAN.md, user request 2026-10-10: "a ton of random quests ...
	resets every week", "3 weekly quests", rewards that explode from the player, quests on the TAB leaderboard).
	Every player gets SlotsPerWeek quests a week, one per tier in Tiers order (Easy, Medium, Hard), drawn from
	Shared/Config/QuestCatalog by Shared/Quests/QuestDraw. The server (QuestService) counts progress and pays a
	quest's reward the moment it completes; the client (QuestController fills the TAB board's Quests panel, FXController.QuestBurst erupts) shows it.
	Decisions (PLAN.md §12, "execute this plan" = the recommendations, 2026-10-10):
	  Q1 reset Monday 00:00 UTC (ResetOffsetHours 0)   Q2 Easy 250 / Medium 500 / Hard 1,000 coins
	  Q3 coins only (Gems are a placeholder)            Q4 everyone in the round sees the eruption
	  Q5 splats on bots count (CountBotVictims)         Q6 custom / test / NoRewards rounds never count
	Data, tune freely. Owner: weekly quests build (lead), 2026-10-10.
]]

export type Tier = "Easy" | "Medium" | "Hard"
export type Reward = { Kind: string, Amount: number }

local QuestConfig = {
	-- false = QuestService counts nothing, draws nothing and pays nothing (the TAB panel hides the quests).
	Enabled = true,
	SlotsPerWeek = 3,
	-- Slot i gets tier Tiers[i] (the panel shows them in this order).
	Tiers = table.freeze({ "Easy", "Medium", "Hard" }) :: { Tier },
	-- What a quest of each tier pays (a template may override with its own Reward).
	Rewards = table.freeze({
		Easy = table.freeze({ Kind = "Coins", Amount = 250 }),
		Medium = table.freeze({ Kind = "Coins", Amount = 500 }),
		Hard = table.freeze({ Kind = "Coins", Amount = 1000 }),
	}) :: { [string]: Reward },
	-- Reward kinds QuestService can pay today (Gems / Xp / chests join when they exist, PLAN.md §5.3).
	RewardKinds = table.freeze({ Coins = true }) :: { [string]: boolean },

	-- The week: week n starts at WeekAnchor + ResetOffsetHours h + n weeks (server unix time, UTC).
	-- 345600 = Monday 1970-01-05 00:00 UTC, the first Monday after the epoch.
	WeekAnchor = 345600,
	ResetOffsetHours = 0,
	-- Mixed into every draw's seed; changing it reshuffles everyone's NEXT draw (stored quests stay).
	Salt = 1,
	-- Templates drawn last week are avoided when the pool allows it.
	AvoidLastWeek = true,

	-- Counting (QuestService).
	-- "Played a round" quests (rounds, wins, top 5, MVP, positive rounds, round score, turf, coins) need the
	-- player deployed at the round end with at least this many seconds in it (the result row's PlayedSeconds).
	MinRoundSeconds = 120,
	-- Splats on bots count (the rotation is mostly bots, Q5).
	CountBotVictims = true,
	-- Double splats: two splats by the same killer within this many seconds (= the HUD's
	-- MatchHud/Models/KillFeats.ChainWindow, so the banner and the quest agree; a spec checks it).
	ChainWindow = 4.5,
	-- Damage is summed in memory and written at most this often (every other event is written at once).
	DamageFlushSeconds = 2,
	-- A safety check for the weekly reset of everyone online (the reset itself is scheduled to the second).
	SafetyTickSeconds = 60,
	-- Quest texts are kept at most this long once filled in (the panel's two lines).
	MaxTextLength = 48,

	-- The reward eruption (client, FXController.QuestBurst; PLAN.md §5).
	Burst = table.freeze({
		PiecesPerCoin = 0.1, -- 250 -> 25, 500 -> 50
		MinPieces = 24,
		MaxPieces = 60,
		Gap = 1.2, -- seconds between two eruptions of one player
		MaxConcurrent = 2, -- eruptions on screen at once (others queue)
		ViewDistance = 220, -- other players' eruptions farther than this from the camera are skipped
	}),
}

return table.freeze(QuestConfig)
