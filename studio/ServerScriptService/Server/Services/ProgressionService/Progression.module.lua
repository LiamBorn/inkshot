--!strict
--[[
	ProgressionService/Progression — grants match rewards from server MatchResults: XP with level-ups,
	currency, lifetime stats and medal counts, once per MatchId per profile. Built on a
	DataService-like object so specs can drive it with a ProfileManager on a MockDataStore.

	Per human combatant in results.Combatants (bots and unresolved ids are skipped):
	  Rewards.compute -> DataService:Update (idempotent by MatchId) -> unlock sync on level-up ->
	  RewardGranted to the owner -> RequestSave.
	The same Update records the match in the profile's RecentMatches (Chat 27B: mode, map, result,
	XP, currency, turf, splats, deaths; newest first, bounded by DataService/MatchHistory) when the
	results carry a MatchId.
	With options.DryRun (Chat 09B test mode) the reports are computed from each profile view and
	nothing is applied, sent or saved.
	(Chat 49) Rewards.compute scales the base part by the row's share of the round played (Participation,
	floor in ProgressionConfig.Participation); RewardGranted, RecentMatches and the reports carry the scaled
	numbers, and the log line of a partial round says how long the player played.
	Never trusts client data, never touches competitive values (HP, damage, ink, speed, MMR).
	(weapon showroom, 2026-10-08, S18) The same update adds the row's splats per weapon (Rewards.MatchStats.WeaponKills)
	to the profile's all-time WeaponKills (schema v5; the showroom's KILLS chip reads them from the profile view).
	(InkShot Inventory build, helper S, 2026-10-13; reference/inventory/build/CONTRACT.md "Consumables") 2× boosts: inside
	the same Update the earned XP is multiplied by ConsumableConfig.multiplierOf(profile.Boosts, "Xp", now) and the earned
	coins (base, turf, splats, headshot / Dominating bonuses) by multiplierOf(profile.Boosts, "Coins", now), rounded;
	level-up bonus coins are not boosted. now = deps.Now (unix seconds, as the match's EndedAt). Profiles without Boosts
	(before schema v10) get x1. The extra XP shows as one more RewardGranted line (ConsumableConfig.XpBoostLabel), so the
	lines still sum to Xp; RewardGranted, RecentMatches and the report carry the boosted numbers (report XpBoost /
	CoinBoost = the extra amounts). Dry runs use the profile view's Boosts the same way.
	Owner: Chat 20 (WeaponKills: weapon showroom stream B).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConsumableConfig = require(ReplicatedStorage.Shared.Config.ConsumableConfig)
local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local PlayerTypes = require(ReplicatedStorage.Shared.Types.Player)
local MatchHistory = require(script.Parent.Parent.DataService.MatchHistory)
local ProfileSchema = require(script.Parent.Parent.DataService.ProfileSchema)
local Rewards = require(script.Parent.Rewards)

type ProfileView = PlayerTypes.ProfileView
type RewardGranted = NetTypes.RewardGranted

export type DataLike = {
	GetView: (player: Player) -> ProfileView?,
	Update: (player: Player, mutator: (profile: any) -> ()) -> (boolean, string?),
	RequestSave: ((player: Player) -> ())?,
}

export type Logger = {
	Info: (self: any, format: string, ...any) -> (),
	Warn: (self: any, format: string, ...any) -> (),
	Error: (self: any, format: string, ...any) -> (),
}

export type Deps = {
	Data: DataLike,
	ResolvePlayer: (combatantId: number) -> Player?,
	SyncUnlocks: ((player: Player) -> ())?,
	SendReward: ((player: Player, payload: RewardGranted) -> ())?,
	Log: Logger?,
	Config: Rewards.Config?,
	Now: (() -> number)?, -- (Chat 27B) unix seconds stamped into RecentMatches; default os.time
}

export type GrantReport = {
	Player: Player,
	CombatantId: number,
	Outcome: Rewards.Outcome,
	Xp: number,
	Currency: number, -- including level-up bonuses
	LevelsGained: number,
	Level: number,
	Duplicate: boolean, -- this MatchId was already rewarded (nothing applied)
	DryRun: boolean?, -- (Chat 09B) test mode: computed from the profile view, nothing applied
	-- (Chat 49) the multiplier the base part got (Rewards.share: the share of the round played, floor applied)
	-- and the row's play time in seconds (nil when the results carry none)
	Share: number?,
	PlayedSeconds: number?,
	-- (Inventory build) the extra XP / coins a running 2× boost added (0 or nil without one)
	XpBoost: number?,
	CoinBoost: number?,
}

-- (Inventory build) The boosted amounts: (xp, coins, extraXp, extraCoins) for a reward under `boosts` at `now`.
local function boosted(reward: Rewards.Reward, boosts: any, now: number): (number, number, number, number)
	local xp = math.max(math.floor(reward.Xp * ConsumableConfig.multiplierOf(boosts, "Xp", now) + 0.5), 0)
	local coins = math.max(math.floor(reward.Currency * ConsumableConfig.multiplierOf(boosts, "Coins", now) + 0.5), 0)
	return xp, coins, xp - reward.Xp, coins - reward.Currency
end

-- (Inventory build) The RewardGranted lines: the reward's, plus the boost's extra XP (so they still sum to Xp).
local function boostedLines(reward: Rewards.Reward, extraXp: number): { any }
	local lines = table.clone(reward.Lines)
	if extraXp > 0 then
		table.insert(lines, { Label = ConsumableConfig.XpBoostLabel, Amount = extraXp })
	end
	return lines
end

-- (Chat 09B) DryRun = compute the reports from each profile view and apply nothing: no profile
-- write, no unlock sync, no RewardGranted, no save (ProgressionService test mode).
export type GrantOptions = {
	DryRun: boolean?,
}

local Progression = {}
Progression.__index = Progression

-- (Chat 49) " -- played 2:00 (20 % of the round): base x0.20" for a partial round's log line, "" for a whole one.
local function shareNote(reward: Rewards.Reward, result: any): string
	if reward.Share >= 1 then
		return ""
	end
	local played = reward.PlayedSeconds
	local clock = if played ~= nil
		then string.format("%d:%02d", math.floor(played / 60), math.floor(played % 60))
		else "?"
	local raw = if type(result) == "table" then result.Participation else nil
	local finite = type(raw) == "number" and raw == raw and math.abs(raw) ~= math.huge
	local participation = if finite then string.format("%d %%", math.floor(math.clamp(raw, 0, 1) * 100 + 0.5)) else "?"
	return string.format(" -- played %s (%s of the round): base x%.2f", clock, participation, reward.Share)
end

type ProgressionFields = {
	_data: DataLike,
	_resolvePlayer: (number) -> Player?,
	_syncUnlocks: ((Player) -> ())?,
	_sendReward: ((Player, RewardGranted) -> ())?,
	_log: Logger?,
	_config: Rewards.Config,
	_dryRuns: { [string]: boolean }, -- "UserId:MatchId" previewed in test mode (duplicates)
	_now: () -> number,
}

export type Progression = typeof(setmetatable({} :: ProgressionFields, Progression))

function Progression.new(deps: Deps): Progression
	assert(type(deps) == "table" and type(deps.Data) == "table", "Progression.new: deps.Data is required")
	assert(type(deps.ResolvePlayer) == "function", "Progression.new: deps.ResolvePlayer is required")
	local fields: ProgressionFields = {
		_data = deps.Data,
		_resolvePlayer = deps.ResolvePlayer,
		_syncUnlocks = deps.SyncUnlocks,
		_sendReward = deps.SendReward,
		_log = deps.Log,
		_config = deps.Config or require(ReplicatedStorage.Shared.Config.ProgressionConfig),
		_dryRuns = {},
		_now = deps.Now or os.time,
	}
	return setmetatable(fields, Progression)
end

--[[
	(Chat 09B) Test mode: the report a grant would produce, from the current profile view. Nothing
	is written, synced, sent or saved; a MatchId previewed before for this player is a Duplicate.
]]
function Progression._preview(
	self: Progression,
	player: Player,
	result: any,
	winner: any,
	matchId: string?,
	modeId: string
): GrantReport?
	local config = self._config
	local view = self._data.GetView(player)
	if view == nil then
		if self._log then
			self._log:Warn("%s (%d): dry run skipped: profile not loaded", player.Name, player.UserId)
		end
		return nil
	end
	local reward = Rewards.compute(result, winner, modeId, config)
	local key = if matchId ~= nil then tostring(player.UserId) .. ":" .. matchId else nil
	if key ~= nil and self._dryRuns[key] then
		return {
			Player = player,
			CombatantId = result.CombatantId,
			Outcome = reward.Outcome,
			Xp = 0,
			Currency = 0,
			LevelsGained = 0,
			Level = view.Level,
			Duplicate = true,
			DryRun = true,
			Share = reward.Share,
			PlayedSeconds = reward.PlayedSeconds,
		}
	end
	local _, currencyRates = Rewards.resolveRates(modeId, config)
	-- (Inventory build) the view's 2× boosts
	local gainedXp, earned, extraXp, extraCoins = boosted(reward, (view :: any).Boosts, self._now())
	local level, _, levels = Rewards.applyXp(view.Level, view.Xp, gainedXp, config)
	local currency = earned + levels * math.max(math.floor(currencyRates.PerLevelUp), 0)
	if key ~= nil then
		self._dryRuns[key] = true
	end
	if self._log then
		self._log:Info(
			"%s (%d): DRY RUN (test mode) %s +%d XP, +%d currency -> level %d; profile unchanged%s",
			player.Name,
			player.UserId,
			reward.Outcome,
			gainedXp,
			currency,
			level,
			shareNote(reward, result)
		)
	end
	return {
		Player = player,
		CombatantId = result.CombatantId,
		Outcome = reward.Outcome,
		Xp = gainedXp,
		Currency = currency,
		LevelsGained = levels,
		Level = level,
		Duplicate = false,
		DryRun = true,
		Share = reward.Share,
		PlayedSeconds = reward.PlayedSeconds,
		XpBoost = extraXp,
		CoinBoost = extraCoins,
	}
end

-- (Chat 09B) Forgets the MatchIds previewed in test mode.
function Progression.ForgetDryRuns(self: Progression)
	table.clear(self._dryRuns)
end

function Progression._grant(
	self: Progression,
	player: Player,
	result: any,
	winner: any,
	matchId: string?,
	modeId: string,
	mapId: string
): GrantReport?
	local config = self._config
	local reward = Rewards.compute(result, winner, modeId, config)
	local _, currencyRates = Rewards.resolveRates(modeId, config)
	local duplicate = false
	local levelsGained, newLevel, currencyGained = 0, 0, 0
	local endedAt = self._now()
	local gainedXp, extraXp, extraCoins = reward.Xp, 0, 0 -- (Inventory build) after the 2× boosts

	local ok, why = self._data.Update(player, function(profile)
		if matchId ~= nil and table.find(profile.RecentMatchIds, matchId) ~= nil then
			duplicate = true
			newLevel = profile.Level
			return
		end
		-- (Inventory build) 2× boosts from the profile's Boosts (schema v10; x1 without)
		local earned
		gainedXp, earned, extraXp, extraCoins = boosted(reward, profile.Boosts, endedAt)
		local level, xp, levels = Rewards.applyXp(profile.Level, profile.Xp, gainedXp, config)
		profile.Level = level
		profile.Xp = xp
		profile.TotalXp = math.min(profile.TotalXp + gainedXp, config.TotalXpMax)

		local currency = earned + levels * math.max(math.floor(currencyRates.PerLevelUp), 0)
		profile.Currency = math.min(profile.Currency + currency, config.CurrencyMax)

		local stats = profile.Stats
		stats.Matches += 1
		if reward.Outcome == "Win" then
			stats.Wins += 1
		end
		stats.Kills += reward.Stats.Kills
		stats.Deaths += reward.Stats.Deaths
		stats.TurfInked += math.floor(reward.Stats.TurfPoints + 0.5)

		-- (weapon showroom, S18) all-time splats per weapon item (profile v5)
		local weaponKills = profile.WeaponKills
		if type(weaponKills) == "table" then
			local weaponKinds = 0
			for _ in weaponKills do
				weaponKinds += 1
			end
			for weaponId, count in reward.Stats.WeaponKills do
				if weaponKills[weaponId] ~= nil then
					weaponKills[weaponId] += count
				elseif weaponKinds < ProfileSchema.MaxWeaponKillKinds then
					weaponKills[weaponId] = count
					weaponKinds += 1
				end
			end
		end

		local kinds = 0
		for _ in profile.Medals do
			kinds += 1
		end
		for _, medal in reward.Stats.Medals do
			if profile.Medals[medal] ~= nil then
				profile.Medals[medal] += 1
			elseif kinds < config.MaxMedalKinds then
				profile.Medals[medal] = 1
				kinds += 1
			end
		end

		if matchId ~= nil then
			table.insert(profile.RecentMatchIds, matchId)
			while #profile.RecentMatchIds > config.RecentMatchMemory do
				table.remove(profile.RecentMatchIds, 1)
			end
			-- (Chat 27B) The PROFILE screen's match history (profile schema v2).
			local summary = MatchHistory.sanitize({
				MatchId = matchId,
				ModeId = modeId,
				MapId = mapId,
				Result = reward.Outcome,
				Xp = gainedXp,
				Currency = currency,
				Turf = reward.Stats.TurfPoints,
				Kills = reward.Stats.Kills,
				Deaths = reward.Stats.Deaths,
				EndedAt = endedAt,
			})
			if summary ~= nil and type(profile.RecentMatches) == "table" then
				profile.RecentMatches = MatchHistory.push(profile.RecentMatches, summary)
			end
		end
		levelsGained, newLevel, currencyGained = levels, level, currency
	end)

	if not ok then
		if self._log then
			self._log:Warn("%s (%d): match reward not applied: %s", player.Name, player.UserId, tostring(why))
		end
		return nil
	end
	local report: GrantReport = {
		Player = player,
		CombatantId = result.CombatantId,
		Outcome = reward.Outcome,
		Xp = if duplicate then 0 else gainedXp,
		Currency = if duplicate then 0 else currencyGained,
		LevelsGained = levelsGained,
		Level = newLevel,
		Duplicate = duplicate,
		Share = reward.Share,
		PlayedSeconds = reward.PlayedSeconds,
		XpBoost = if duplicate then 0 else extraXp,
		CoinBoost = if duplicate then 0 else extraCoins,
	}
	if duplicate then
		if self._log then
			self._log:Info("%s (%d): match %s already rewarded; skipped", player.Name, player.UserId, tostring(matchId))
		end
		return report
	end

	if levelsGained > 0 and self._syncUnlocks then
		self._syncUnlocks(player)
	end
	if self._sendReward then
		local payload: RewardGranted = {
			Xp = gainedXp,
			Currency = currencyGained,
			Lines = boostedLines(reward, extraXp),
			LeveledUp = levelsGained > 0,
		}
		-- (audit 2026-11-12, client_ui_hud#9) the round's MatchId: an optional field the results screen matches rewards by
		;(payload :: any).MatchId = matchId
		self._sendReward(player, payload)
	end
	local save = self._data.RequestSave
	if save then
		save(player)
	end
	if self._log then
		self._log:Info(
			"%s (%d): %s +%d XP, +%d currency -> level %d%s%s%s",
			player.Name,
			player.UserId,
			reward.Outcome,
			gainedXp,
			currencyGained,
			newLevel,
			if levelsGained > 0 then string.format(" (LEVEL UP x%d)", levelsGained) else "",
			shareNote(reward, result),
			if extraXp > 0 or extraCoins > 0 then string.format(" (2x boosts: +%d XP, +%d coins)", extraXp, extraCoins) else ""
		)
	end
	return report
end

--[[
	Grants rewards to every human combatant in `results` (Types/Match.MatchResults). Malformed
	results are logged and ignored; a failure for one player never blocks the others. Returns one
	report per rewarded (or duplicate) player. options.DryRun (Chat 09B, test mode) only computes
	the reports.
]]
function Progression.GrantMatchRewards(self: Progression, results: any, options: GrantOptions?): { GrantReport }
	local dryRun = options ~= nil and options.DryRun == true
	local reports: { GrantReport } = {}
	if type(results) ~= "table" or type(results.Combatants) ~= "table" or type(results.Winner) ~= "table" then
		if self._log then
			self._log:Error("GrantMatchRewards: malformed MatchResults (need Winner and Combatants tables)")
		end
		return reports
	end
	local config = self._config
	local matchId: string? = nil
	if type(results.MatchId) == "string" and #results.MatchId > 0 and #results.MatchId <= config.MatchIdMaxLength then
		matchId = results.MatchId
	else
		-- (audit 2026-11-13, Lows: server_meta#35) results without a valid MatchId grant nothing: they could not be
		-- recognised a second time (they were paid without de-duplication). MatchService gives every match a GUID.
		if self._log then
			self._log:Error("GrantMatchRewards: results without a valid MatchId; nothing granted (they could not be de-duplicated)")
		end
		return reports
	end
	local modeId = if type(results.ModeId) == "string" then results.ModeId else ""
	local mapId = if type(results.MapId) == "string" then results.MapId else ""
	if Rewards.outcome({}, results.Winner, config) == "NoContest" and self._log then
		self._log:Info("match %s is a no contest (%s): participation rewards only", tostring(matchId), tostring(results.Winner.Reason))
	end

	local seen: { [Player]: boolean } = {}
	for _, result in ipairs(results.Combatants) do
		if type(result) ~= "table" or type(result.CombatantId) ~= "number" then
			continue
		end
		local player = self._resolvePlayer(result.CombatantId)
		if player == nil or seen[player] then
			continue -- bots, players who left, duplicate entries
		end
		seen[player] = true
		local ok, reportOrError
		if dryRun then
			ok, reportOrError = pcall(self._preview, self, player, result, results.Winner, matchId, modeId)
		else
			ok, reportOrError = pcall(self._grant, self, player, result, results.Winner, matchId, modeId, mapId)
		end
		if not ok then
			if self._log then
				self._log:Error("%s: reward grant failed: %s", player.Name, tostring(reportOrError))
			end
		elseif reportOrError ~= nil then
			table.insert(reports, reportOrError)
		end
	end
	return reports
end

return Progression
