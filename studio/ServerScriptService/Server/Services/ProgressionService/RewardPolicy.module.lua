--!strict
--[[
	RewardPolicy — the test-reward rule (Chat 09B): test and practice matches never grant XP,
	currency or stats to real profiles.
	  * A match started with MatchSettings.NoRewards = true grants nothing. MatchEnded fires as
	    Results begins, while the ending match is still MatchService's current match, so the caller
	    passes MatchService:GetMatchId() / GetMatchSettings() and the rule compares the MatchId.
	  * Specs that grant results directly (no match) use ProgressionService:SetTestMode(true): every
	    grant becomes a dry run (Progression options.DryRun).
	Match-source rule (Chat 24B, security L1, Documentation/SECURITY.md §4): rewards come from
	matchmaking only. A custom-lobby match ("Custom": its host chooses the score limit, the duration,
	the bots and the teams, so a 30-second FFA with ScoreLimit 1 against bots paid a Win) and a "Test"
	match grant no XP, currency or stats, like Splatoon's private battles. The source is the results'
	Source (MatchService tags it) or, for the running match, MatchService:GetMatchSource().
	(audit 2026-11-13, Lows: server_meta#35) Only a RewardedSources source ("Queue") is rewarded: an unknown or
	missing source grants nothing (it was paid as "Queue").
	Admin-power rule (admin dashboard 2026-10-14, match helper; reference/admin_dashboard PLAN §11 D6 A): a player who
	used an admin power in the round (AdminService.Powers.UsedThisRound, passed in) earns no XP, coins, stats or quest
	progress for it: isAdminRound / withoutAdmins.
	Pure (no services).
	Owner: Chat 20 (test-reward rule: Chat 09B; match-source rule: Chat 24B).
]]

local RewardPolicy = {}

-- Chat 24B (L1): match sources that grant nothing.
RewardPolicy.UnrewardedSources = table.freeze({ Custom = true, Test = true })

-- (audit 2026-11-13, Lows: server_meta#35) the match sources that ARE rewarded: only these pay (isUnrewardedSource fails
-- closed). MatchService stamps every results' Source: "Queue", "Custom" or "Test".
RewardPolicy.RewardedSources = table.freeze({ Queue = true })

-- (audit 2026-11-13, decision 2 / server_match#13) switches: a match that ended in an error pays nothing (true = the old
-- no-contest base), and under MinRewardSeconds of play a round pays no base, whole rounds included (0 = the old
-- Chat 49 rule: a whole round is never floored). Rewards.share and isNoRewardsMatch read them.
RewardPolicy.PayFailedMatches = false
RewardPolicy.MinRewardSeconds = 30

-- (audit 2026-11-13, decision 2) True when `results` come from a failed match (MatchMachine: an error end is a Draw with
-- Winner.Reason "Error") and failed matches do not pay.
function RewardPolicy.isFailedMatch(results: any): boolean
	return RewardPolicy.PayFailedMatches ~= true
		and type(results) == "table"
		and type(results.Winner) == "table"
		and results.Winner.Reason == "Error"
end

-- True when `results` belong to the running match and that match's settings say NoRewards.
function RewardPolicy.isNoRewardsMatch(results: any, currentMatchId: string?, currentSettings: any): boolean
	if RewardPolicy.isFailedMatch(results) then -- (audit 2026-11-13, decision 2) a failed match pays nothing
		return true
	end
	if type(results) ~= "table" or type(results.MatchId) ~= "string" then
		return false
	end
	if currentMatchId == nil or results.MatchId ~= currentMatchId then
		return false
	end
	return type(currentSettings) == "table" and currentSettings.NoRewards == true
end

--[[
	Chat 24B (L1): the source of the match `results` belong to — results.Source, else the running
	match's source when the ids match — or nil when unknown, which is never rewarded (audit 2026-11-13, Lows: server_meta#35:
	it was treated as "Queue").
]]
function RewardPolicy.sourceOf(results: any, currentMatchId: string?, currentSource: string?): string?
	if type(results) ~= "table" then
		return nil
	end
	if type(results.Source) == "string" then
		return results.Source
	end
	if currentMatchId ~= nil and results.MatchId == currentMatchId then
		return currentSource
	end
	return nil
end

-- Chat 24B (L1): true when a match of `source` grants no rewards. (audit 2026-11-13, Lows: server_meta#35) Fails
-- closed: only a RewardedSources source is rewarded; Custom, Test and an unknown or missing source grant nothing (nil
-- and unknown names were rewarded as "Queue").
function RewardPolicy.isUnrewardedSource(source: string?): boolean
	return source == nil or RewardPolicy.UnrewardedSources[source] == true or RewardPolicy.RewardedSources[source] ~= true
end

--[[
	(admin dashboard 2026-10-14, D6 A) True when `player` used an admin power this round and so earns nothing for it.
	`usedThisRound` is AdminService.Powers.UsedThisRound (a power switched on since the round started, or one still on);
	nil, an error or a non-true answer: false (rewarded as usual).
]]
function RewardPolicy.isAdminRound(player: any, usedThisRound: ((player: any) -> boolean)?): boolean
	if player == nil or usedThisRound == nil then
		return false
	end
	local ok, used = pcall(usedThisRound, player)
	return ok and used == true
end

-- (admin dashboard 2026-10-14, D6 A) `resolve` (combatant id -> player) without the players isAdminRound skips; the
-- Name of each player it skips is added to `skipped` (when given).
function RewardPolicy.withoutAdmins(
	resolve: (combatantId: number) -> any,
	usedThisRound: ((player: any) -> boolean)?,
	skipped: { string }?
): (combatantId: number) -> any
	return function(combatantId: number): any
		local player = resolve(combatantId)
		if player ~= nil and RewardPolicy.isAdminRound(player, usedThisRound) then
			if skipped ~= nil then
				table.insert(skipped, tostring(player.Name))
			end
			return nil
		end
		return player
	end
end

return table.freeze(RewardPolicy)
