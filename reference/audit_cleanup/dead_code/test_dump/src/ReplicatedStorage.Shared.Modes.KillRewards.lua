--!strict
--[[
	KillRewards — the coins one splat earns (Figma "Gameplay Polishing" points feed, user request 2026-10-07:
	"+200p, +100p and +200p Dominating ... for the user to see how much coins they are getting"). Shared by the
	server's payout (MatchService/MatchMachine counts the bonuses, ProgressionService/Rewards pays them with the
	match reward) and the HUD's points feed (UIController/MatchHud/Screens/CombatTextScreen), so the feed shows
	what the payout adds. Pure.

	  every splat              Currency.PerSplat
	  Headshot                 + Currency.PerHeadshot when the finishing hit was a head hit
	                           (EliminationEvent.Headshot)
	  Dominating!              + Currency.PerDominating for the splat that brings the killer's streak (splats in
	                           a row without being splatted) to KillBonuses.DominatingStreak (once per streak)
	  Assisting                Currency.PerAssist for a splat the player helped with: it damaged the victim within
	                           Health.AssistWindow and someone else finished it (EliminationEvent.AssistIds;
	                           MatchMachine counts the Assists stat, Rewards pays Assists x PerAssist). (2026-10-08,
	                           user request: "include 'Assisting' for coins earning".)
	ProgressionConfig.ModeOverrides[modeId].Currency applies, like Rewards.resolveRates.

	  KillRewards.rates(modeId?) -> Rates
	  KillRewards.isDominating(streakAfter) -> boolean
	  KillRewards.forSplat(headshot, streakAfter, modeId?) -> Reward
	  KillRewards.forAssist(modeId?) -> AssistReward
	  KillRewards.isAssist(event, combatantId) -> boolean
	  KillRewards.advanceStreak(streaks, event) -> number   (2026-10-08) the streak rule for clients that
	                           track it themselves (FXController's coin drop): like MatchMachine's KillBonus and
	                           the HUD's KillFeats, any splat ends the victim's streak and a credited splat adds
	                           one to the killer's
]]

local ProgressionConfig = require(script.Parent.Parent.Config.ProgressionConfig)

export type Rates = { PerSplat: number, PerHeadshot: number, PerDominating: number, PerAssist: number }

export type Line = {
	Kind: "Splat" | "Headshot" | "Dominating" | "Assist",
	Label: string,
	Amount: number,
}

export type Reward = {
	Splat: number,
	Headshot: number, -- 0 when not earned
	Dominating: number, -- 0 when not earned
	Total: number,
	Lines: { Line }, -- the splat line, then the bonus lines earned
}

-- (2026-10-08) the coins one assist earns
export type AssistReward = {
	Assist: number,
	Total: number,
	Lines: { Line }, -- the "Assisting" line
}

local KillRewards = {}

KillRewards.Labels = table.freeze({
	Splat = "Eliminated",
	Headshot = "Headshot",
	Dominating = "Dominating!",
	Assist = "Assisting",
})

local function finite(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

function KillRewards.rates(modeId: string?): Rates
	local currency: any = ProgressionConfig.Currency
	local rates: Rates = {
		PerSplat = currency.PerSplat or 0,
		PerHeadshot = currency.PerHeadshot or 0,
		PerDominating = currency.PerDominating or 0,
		PerAssist = currency.PerAssist or 0,
	}
	local overrides: any = ProgressionConfig.ModeOverrides
	local override = if modeId ~= nil and type(overrides) == "table" then overrides[modeId] else nil
	local currencyOverride = if type(override) == "table" then override.Currency else nil
	if type(currencyOverride) == "table" then
		for key in rates do
			local value = currencyOverride[key]
			if finite(value) then
				(rates :: any)[key] = value
			end
		end
	end
	return rates
end

-- The splat that brought the killer's streak to KillBonuses.DominatingStreak.
function KillRewards.isDominating(streakAfter: number): boolean
	return streakAfter == ProgressionConfig.KillBonuses.DominatingStreak
end

function KillRewards.forSplat(headshot: boolean, streakAfter: number, modeId: string?): Reward
	local rates = KillRewards.rates(modeId)
	local splat = math.max(0, rates.PerSplat)
	local head = if headshot then math.max(0, rates.PerHeadshot) else 0
	local dominating = if KillRewards.isDominating(streakAfter) then math.max(0, rates.PerDominating) else 0
	local lines: { Line } = { { Kind = "Splat", Label = KillRewards.Labels.Splat, Amount = splat } }
	if head > 0 then
		table.insert(lines, { Kind = "Headshot", Label = KillRewards.Labels.Headshot, Amount = head })
	end
	if dominating > 0 then
		table.insert(lines, { Kind = "Dominating", Label = KillRewards.Labels.Dominating, Amount = dominating })
	end
	return {
		Splat = splat,
		Headshot = head,
		Dominating = dominating,
		Total = splat + head + dominating,
		Lines = lines,
	}
end

--[[
	(2026-10-08) Applies one elimination to `streaks` ({ [combatantId] = splats in a row without being splatted }):
	the victim's streak ends; a credited splat (a killer that is not the victim) adds one to the killer's.
	Returns the killer's streak after it (0 when nobody is credited), ready for forSplat's `streakAfter`.
]]
function KillRewards.advanceStreak(streaks: { [number]: number }, event: any): number
	if type(event) ~= "table" or type(event.VictimId) ~= "number" then
		return 0
	end
	local victim = event.VictimId
	local killer = event.KillerId
	streaks[victim] = 0
	if type(killer) ~= "number" or killer == victim then
		return 0
	end
	local after = (streaks[killer] or 0) + 1
	streaks[killer] = after
	return after
end

-- (2026-10-08) An assist on a splat: PerAssist (the payout pays the same per Assists stat).
function KillRewards.forAssist(modeId: string?): AssistReward
	local assist = math.max(0, KillRewards.rates(modeId).PerAssist)
	return {
		Assist = assist,
		Total = assist,
		Lines = { { Kind = "Assist", Label = KillRewards.Labels.Assist, Amount = assist } },
	}
end

-- (2026-10-08) Whether `combatantId` assisted the splat in `event` (in its AssistIds, and neither its killer nor
-- its victim), like MatchMachine's Assists count.
function KillRewards.isAssist(event: any, combatantId: number?): boolean
	if type(event) ~= "table" or type(combatantId) ~= "number" or type(event.AssistIds) ~= "table" then
		return false
	end
	if event.KillerId == combatantId or event.VictimId == combatantId then
		return false
	end
	return table.find(event.AssistIds, combatantId) ~= nil
end

return KillRewards
