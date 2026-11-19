--!strict
--[[
	ProgressionService/Rewards — pure reward maths: outcome per combatant, XP/currency from one
	CombatantResult (INKWAVE formula, ProgressionConfig), and the level curve.

	XP  = round(base * share) + round(turf * PerTurfPoint) + splats * PerSplat (+ assists/medals when configured)
	base: Win 1200 | Draw round(1200 * 0.5) = 600 | Loss / no contest 500
	Coins = round(base coins * share + turf * 0.05 + splats * 5 + medals * 20 (+ assists when configured)
	        + headshot splats * 3 + Dominating streaks * 5)   (2026-10-07, Gameplay Polishing: KillRewards)
	share (Chat 49, rewards scaled by time played): the row's Participation (MatchService: the player's play
	time / the round's play time, 0..1) with the floor ProgressionConfig.Participation (a partial round under
	MinShare of the round or under MinSeconds of play: 0); 1 for a whole round or a row without Participation.
	Level: while xp >= XpToNextLevel(level): xp -= threshold, level += 1 (leftover carries over).
	Inputs come from the server's MatchResults only and are sanitised (non-finite -> 0, negative -> 0,
	capped by MatchStatCaps). Nothing here reads client data.
	(weapon showroom, 2026-10-08, S18) MatchStats.WeaponKills: the row's splats per weapon item (MatchService), catalog
	weapon / sub ids only, each capped like Kills; Progression adds them to the profile's WeaponKills. They pay nothing.
	Owner: Chat 20 (participation share: Chat 49; WeaponKills: weapon showroom stream B).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local RewardPolicy = require(script.Parent.RewardPolicy) -- (audit 2026-11-13, decision 2) MinRewardSeconds

type RewardLine = NetTypes.RewardLine
type XpRates = ProgressionConfig.XpRates
type CurrencyRates = ProgressionConfig.CurrencyRates

export type Config = typeof(ProgressionConfig)
export type Outcome = "Win" | "Loss" | "Draw" | "NoContest"

export type MatchStats = {
	TurfPoints: number,
	Kills: number,
	Deaths: number,
	Assists: number,
	Medals: { string },
	Headshots: number, -- (2026-10-07) splats whose finishing hit was a head hit
	Dominations: number, -- (2026-10-07) "Dominating" streaks (ProgressionConfig.KillBonuses)
	WeaponKills: { [string]: number }, -- (weapon showroom, S18) splats per weapon / sub item id
}

export type Reward = {
	Outcome: Outcome,
	Xp: number,
	Currency: number, -- before level-up bonuses
	Lines: { RewardLine }, -- XP breakdown for the results screen (sums to Xp)
	Stats: MatchStats, -- the sanitised numbers the reward was computed from
	-- (Chat 49) the multiplier applied to the base part (0..1: Rewards.share) and the row's play time (nil when
	-- the row has none)
	Share: number,
	PlayedSeconds: number?,
}

local Rewards = {}

-- XP line labels (stable ids; the UI localises them).
Rewards.Labels = table.freeze({
	Win = "Win",
	Draw = "Draw",
	Match = "Match",
	Turf = "Turf",
	Splats = "Splats",
	Assists = "Assists",
	Medals = "Medals",
})

local function isFinite(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function round(value: number): number
	return math.floor(value + 0.5)
end

local function sanitizeCount(value: any, cap: number, whole: boolean): number
	if not isFinite(value) or value <= 0 then
		return 0
	end
	local clamped = math.min(value, cap)
	return if whole then math.floor(clamped) else clamped
end

-- (weapon showroom, 2026-10-08, S18) A row's WeaponKills: catalog weapon / sub ids, whole counts > 0 capped at `cap`.
-- (2026-10-13, weapons screen build, helper S; decision D11) catalog specials too (the ability cards' KILLS).
local MAX_WEAPON_KINDS = 16
local function sanitizeWeaponKills(value: any, cap: number): { [string]: number }
	local kills: { [string]: number } = {}
	if type(value) ~= "table" then
		return kills
	end
	local kinds = 0
	for id, count in value do
		local item = if type(id) == "string" then ItemCatalog.Items[id] else nil
		local whole = sanitizeCount(count, cap, true)
		if
			item ~= nil
			and (item.Kind == "Weapon" or item.Kind == "SubWeapon" or item.Kind == "Special")
			and whole > 0
			and kinds < MAX_WEAPON_KINDS
		then
			kinds += 1
			kills[id] = whole
		end
	end
	return kills
end

-- Clamped, finite copies of the stats in a CombatantResult.
function Rewards.sanitizeStats(result: any, config: Config?): MatchStats
	local caps = (config or ProgressionConfig).MatchStatCaps
	local source: { [string]: any } = if type(result) == "table" then result else {}
	local medals: { string } = {}
	if type(source.Medals) == "table" then
		for _, medal in ipairs(source.Medals) do
			if #medals >= caps.Medals then
				break
			end
			if type(medal) == "string" and #medal > 0 and #medal <= caps.MedalIdLength then
				table.insert(medals, medal)
			end
		end
	end
	return {
		TurfPoints = sanitizeCount(source.TurfPoints, caps.TurfPoints, false),
		Kills = sanitizeCount(source.Kills, caps.Kills, true),
		Deaths = sanitizeCount(source.Deaths, caps.Deaths, true),
		Assists = sanitizeCount(source.Assists, caps.Assists, true),
		Medals = medals,
		Headshots = sanitizeCount(source.Headshots, caps.Headshots, true),
		Dominations = sanitizeCount(source.Dominations, caps.Dominations, true),
		WeaponKills = sanitizeWeaponKills(source.WeaponKills, caps.Kills),
	}
end

-- Win / Loss / Draw / NoContest for one combatant against the match's WinnerResult.
function Rewards.outcome(result: any, winner: any, config: Config?): Outcome
	local resolved = config or ProgressionConfig
	if type(winner) ~= "table" or type(result) ~= "table" then
		return "NoContest"
	end
	if type(winner.Reason) == "string" and table.find(resolved.NoContestReasons, winner.Reason) ~= nil then
		return "NoContest"
	end
	if winner.Kind == "Draw" then
		return "Draw"
	elseif winner.Kind == "Team" then
		local teamId = winner.TeamId
		if type(teamId) == "number" and teamId > 0 and result.TeamId == teamId then
			return "Win"
		end
		return "Loss"
	elseif winner.Kind == "Combatant" then
		if type(winner.CombatantId) == "number" and result.CombatantId == winner.CombatantId then
			return "Win"
		end
		return "Loss"
	end
	return "NoContest"
end

--[[
	(Chat 49) The share 0..1 of the base reward (Win / Loss / Draw / no contest) a combatant earns: its
	CombatantResult.Participation (MatchService: its play time / the round's play time), with the floor
	ProgressionConfig.Participation: a partial round under MinShare of the round's play time, or under MinSeconds
	of play (PlayedSeconds), pays no base. A whole round (Participation >= 1) always pays the full base. A row
	without Participation (nil: results from older producers, direct grants) counts as the whole round; a
	malformed one (not a finite number) pays no base (fail closed).
]]
function Rewards.share(result: any, config: Config?): number
	local rules = (config or ProgressionConfig).Participation
	local source: { [string]: any } = if type(result) == "table" then result else {}
	local participation = source.Participation
	if participation == nil then
		return 1
	end
	if not isFinite(participation) then
		return 0
	end
	local share = math.clamp(participation, 0, 1)
	if share >= 1 then
		-- (audit 2026-11-13, decision 2 / server_match#13) a whole round under RewardPolicy.MinRewardSeconds of play pays no
		-- base either (0 = off: as before, a whole round is never floored); partial rounds keep the config floor below
		local playedFor = source.PlayedSeconds
		if RewardPolicy.MinRewardSeconds > 0 and isFinite(playedFor) and playedFor < RewardPolicy.MinRewardSeconds then
			return 0
		end
		return 1
	end
	if share < rules.MinShare then
		return 0
	end
	local played = source.PlayedSeconds
	if played ~= nil and (not isFinite(played) or played < rules.MinSeconds) then
		return 0
	end
	return share
end

-- Rates for a mode: the defaults with ModeOverrides[modeId] applied.
function Rewards.resolveRates(modeId: string?, config: Config?): (XpRates, CurrencyRates)
	local resolved = config or ProgressionConfig
	local xp = table.clone(resolved.Xp)
	local currency = table.clone(resolved.Currency)
	local override = if modeId then resolved.ModeOverrides[modeId] else nil
	if override then
		local xpOverride: { [string]: number } = override.Xp or {}
		local currencyOverride: { [string]: number } = override.Currency or {}
		for key, value in xpOverride do
			if (xp :: any)[key] ~= nil and isFinite(value) then
				(xp :: any)[key] = value
			end
		end
		for key, value in currencyOverride do
			if (currency :: any)[key] ~= nil and isFinite(value) then
				(currency :: any)[key] = value
			end
		end
	end
	return xp, currency
end

--[[
	The reward one combatant earns from a match (pure; no level-ups applied). (Chat 49) The base part (XP line
	and coins) is multiplied by Rewards.share(result); the per-action parts are not.
]]
function Rewards.compute(result: any, winner: any, modeId: string?, config: Config?): Reward
	local resolved = config or ProgressionConfig
	local outcome: Outcome = Rewards.outcome(result, winner, resolved)
	local xpRates, currencyRates = Rewards.resolveRates(modeId, resolved)
	local stats = Rewards.sanitizeStats(result, resolved)
	local medalCount = #stats.Medals
	local share = Rewards.share(result, resolved)
	local played: number? = nil
	if type(result) == "table" and isFinite(result.PlayedSeconds) then
		played = math.max(result.PlayedSeconds, 0)
	end

	local baseLabel, baseXp, baseCurrency
	if outcome == "Win" then
		baseLabel, baseXp, baseCurrency = Rewards.Labels.Win, xpRates.Win, currencyRates.Win
	elseif outcome == "Draw" then
		baseLabel = Rewards.Labels.Draw
		baseXp = round(xpRates.Win * xpRates.DrawFactor)
		baseCurrency = round(currencyRates.Win * currencyRates.DrawFactor)
	else
		baseLabel, baseXp, baseCurrency = Rewards.Labels.Match, xpRates.Loss, currencyRates.Loss
	end

	-- Lines never go negative (a misconfigured override cannot take XP away) and sum to the total.
	local function amount(value: number): number
		return math.max(round(value), 0)
	end
	local lines: { RewardLine } = {
		{ Label = baseLabel, Amount = amount(baseXp * share) },
		{ Label = Rewards.Labels.Turf, Amount = amount(stats.TurfPoints * xpRates.PerTurfPoint) },
		{ Label = Rewards.Labels.Splats, Amount = amount(stats.Kills * xpRates.PerSplat) },
	}
	if xpRates.PerAssist > 0 then
		table.insert(lines, { Label = Rewards.Labels.Assists, Amount = amount(stats.Assists * xpRates.PerAssist) })
	end
	if xpRates.PerMedal > 0 then
		table.insert(lines, { Label = Rewards.Labels.Medals, Amount = amount(medalCount * xpRates.PerMedal) })
	end
	local totalXp = 0
	for _, line in lines do
		totalXp += line.Amount
	end

	local currency = baseCurrency * share
		+ stats.TurfPoints * currencyRates.PerTurfPoint
		+ stats.Kills * currencyRates.PerSplat
		+ stats.Assists * currencyRates.PerAssist
		+ medalCount * currencyRates.PerMedal
		+ stats.Headshots * currencyRates.PerHeadshot
		+ stats.Dominations * currencyRates.PerDominating

	return {
		Outcome = outcome,
		Xp = totalXp,
		Currency = math.max(round(currency), 0),
		Lines = lines,
		Stats = stats,
		Share = share,
		PlayedSeconds = played,
	}
end

--[[
	Adds `gained` XP at (level, xp) and applies every level-up it pays for. Returns
	(newLevel, newXp, levelsGained). At the max level XP stops at that level's threshold.
]]
function Rewards.applyXp(level: number, xp: number, gained: number, config: Config?): (number, number, number)
	local resolved = config or ProgressionConfig
	local limits = resolved.Level
	local current = math.clamp(math.floor(if isFinite(level) then level else limits.Start), limits.Start, limits.Max)
	local total = math.max(math.floor(if isFinite(xp) then xp else 0), 0)
		+ math.max(math.floor(if isFinite(gained) then gained else 0), 0)
	local levels = 0
	while current < limits.Max do
		local need = resolved.XpToNextLevel(current)
		if total < need then
			break
		end
		total -= need
		current += 1
		levels += 1
	end
	if current >= limits.Max then
		total = math.min(total, resolved.XpToNextLevel(limits.Max))
	end
	return current, total, levels
end

-- Lifetime XP needed to reach `level` from the start level.
function Rewards.totalXpToReach(level: number, config: Config?): number
	local resolved = config or ProgressionConfig
	local total = 0
	for reached = resolved.Level.Start, math.min(level, resolved.Level.Max) - 1 do
		total += resolved.XpToNextLevel(reached)
	end
	return total
end

return Rewards
