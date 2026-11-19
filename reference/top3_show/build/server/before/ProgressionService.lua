--!strict
--[[
	ProgressionService — XP, levels, currency and lifetime stats granted from server MatchResults
	(INKWAVE formula: win 1200 / loss 500 + 1 per turf point + 40 per splat; draw = half the win base;
	level-up threshold 800 + 350 * level). Sends RewardGranted to each rewarded player. Never trusts
	client amounts and never changes competitive values.

	Public API (Documentation/CONTRACTS.md §6):
	  :GrantMatchRewards(results: MatchResults)   -- also connected to MatchService.MatchEnded
	Additive: returns one GrantReport per rewarded player (tests/diagnostics).
	Match-source rule (Chat 24B, security L1): results of a "Custom" (custom lobby) or "Test" match
	grant nothing (RewardPolicy; MatchResults.Source / MatchService:GetMatchSource()).
	Test-reward rule (Chat 09B): results of the running match whose MatchSettings say NoRewards
	grant nothing (RewardPolicy); :SetTestMode(true) (tests only) turns every grant into a dry run
	(reports computed from the profile view, nothing written, sent or saved); :IsTestMode().
	Combatant -> player mapping: Player attribute Keys.PlayerAttributes.CombatantId (CharacterService),
	falling back to the combatant record's UserId attribute. Bots are skipped.
	Time played (Chat 49): the win / loss / draw base is scaled by each row's share of the round played
	(CombatantResult.Participation from MatchService; floor ProgressionConfig.Participation); per-action parts
	stay as earned. :GetLastGrant() (additive, diagnostics) returns what the last grant did.
	(weekly quests, 2026-10-10, server helper; reference/quests/CONTRACT.md §5) Granted: Signal<(Player, { MatchId,
	Currency, Xp })> fires for each player a match grant actually paid (not dry runs, not duplicates); QuestService
	counts the coins quests from it.
	(admin dashboard 2026-10-14, match helper; reference/admin_dashboard PLAN §11 D6 A) A player who used an admin power
	in the round (AdminService.Powers.UsedThisRound) earns nothing for it: its row is skipped like a bot's (no XP, coins,
	stats, RecentMatches, RewardGranted or Granted; RewardPolicy.withoutAdmins), named in GetLastGrant().AdminSkipped.
	Powers.ResetRound() runs at every MatchStarted, so only powers still on (or switched on later) count for a round.
	Remote: RewardGranted (Net.Server.Fire to each rewarded player).
	Owner: Chat 20.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)
local MatchTypes = require(ReplicatedStorage.Shared.Types.Match)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local DataService = require(script.Parent.DataService)
local InventoryService = require(script.Parent.InventoryService)
local MatchService = require(script.Parent.MatchService)
local Progression = require(script.Progression)
local RewardPolicy = require(script.RewardPolicy)
-- (admin dashboard 2026-10-14) D6 A: admins who used a power this round earn nothing; pure store, requires only Players
local Powers = require(script.Parent.AdminService.Powers)

type MatchResults = MatchTypes.MatchResults
type RewardGranted = NetTypes.RewardGranted

local log = Log.new("ProgressionService")

local ProgressionService = {
	Name = "ProgressionService",
	Dependencies = { "DataService", "InventoryService", "MatchService" },
	-- (weekly quests, 2026-10-10) a match grant paid this player (after the write; never for dry runs / duplicates)
	Granted = Signal.new() :: Signal.Signal<Player, { MatchId: string, Currency: number, Xp: number }>,
}

--[[
	(Chat 49) What the last GrantMatchRewards call did (diagnostics, live specs): the reports (test-mode dry runs
	included) or, when nothing was computed, why: "NoRewards" (a NoRewards match), "Custom" / "Test" (an
	unrewarded match source), "NotReady" (before Init).
]]
export type LastGrant = {
	MatchId: string?,
	Skipped: string?,
	DryRun: boolean,
	Reports: { Progression.GrantReport },
	AdminSkipped: { string }?, -- (admin dashboard 2026-10-14) players who used an admin power this round (no rewards)
}

local progression: Progression.Progression? = nil
local maid = Maid.new()
local testMode = false -- (Chat 09B) every grant is a dry run while on (SetTestMode, tests only)
local lastGrant: LastGrant? = nil
-- (admin dashboard 2026-10-14) names of the players the current grant skipped for admin powers (RewardPolicy.withoutAdmins)
local adminSkipped: { string } = {}

-- The running match's id, resolved settings and (Chat 24B) source (MatchEnded fires while the match is
-- current).
local function currentMatch(): (string?, any, string?)
	local ok, matchId, settings, source = pcall(function(): (string?, any, string?)
		local service = MatchService :: any
		local getSource = service.GetMatchSource
		return service:GetMatchId(), service:GetMatchSettings(), if getSource ~= nil then getSource(service) else nil
	end)
	if not ok then
		return nil, nil, nil
	end
	return matchId, settings, source
end

-- The Player behind a CombatantId, or nil for bots / players who left.
local function resolvePlayer(combatantId: number): Player?
	for _, player in Players:GetPlayers() do
		if player:GetAttribute(Keys.PlayerAttributes.CombatantId) == combatantId then
			return player
		end
	end
	local records = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
	local record = if records then records:FindFirstChild(tostring(combatantId)) else nil
	if record ~= nil and record:GetAttribute(Keys.CombatantAttributes.Kind) == "Player" then
		local userId = record:GetAttribute(Keys.CombatantAttributes.UserId)
		if type(userId) == "number" then
			return Players:GetPlayerByUserId(userId)
		end
	end
	return nil
end

function ProgressionService:Init()
	progression = Progression.new({
		Data = {
			GetView = function(player: Player)
				return DataService:GetView(player)
			end,
			Update = function(player: Player, mutator: (profile: any) -> ())
				return DataService:Update(player, mutator)
			end,
			RequestSave = function(player: Player)
				DataService:RequestSave(player)
			end,
		},
		-- (admin dashboard 2026-10-14, D6 A) an admin who used a power this round is skipped like a bot
		ResolvePlayer = RewardPolicy.withoutAdmins(resolvePlayer, Powers.UsedThisRound, adminSkipped),
		SyncUnlocks = function(player: Player)
			InventoryService:SyncUnlocks(player)
		end,
		SendReward = function(player: Player, payload: RewardGranted)
			if player.Parent ~= nil then
				Net.Server.Fire("RewardGranted", player, payload)
			end
		end,
		Log = log,
	})

	-- Chat 09 builds MatchService in parallel: connect once its MatchEnded signal exists.
	local matchEnded = (MatchService :: any).MatchEnded
	if type(matchEnded) == "table" and type(matchEnded.Connect) == "function" then
		maid:Add(matchEnded:Connect(function(results: MatchResults)
			ProgressionService:GrantMatchRewards(results)
		end))
	else
		log:Info("MatchService.MatchEnded is not available yet; rewards are granted through GrantMatchRewards only")
	end
	-- (admin dashboard 2026-10-14, D6 A) a new round: only powers still on (or switched on later) count against it
	local matchStarted = (MatchService :: any).MatchStarted
	if type(matchStarted) == "table" and type(matchStarted.Connect) == "function" then
		maid:Add(matchStarted:Connect(function()
			Powers.ResetRound()
		end))
	end
end

function ProgressionService:Start() end

function ProgressionService:Stop()
	maid:Cleanup()
end

--[[
	Grants XP/currency/stats to every human combatant in `results` (server data from
	MatchService/ModeDefinition.BuildResults) and fires RewardGranted to each of them. Idempotent per
	MatchId. Returns one report per rewarded player.
]]
function ProgressionService:GrantMatchRewards(results: MatchResults): { Progression.GrantReport }
	local resultsId: string? = if type(results) == "table" and type(results.MatchId) == "string" then results.MatchId else nil
	local function skipped(reason: string): { Progression.GrantReport }
		lastGrant = { MatchId = resultsId, Skipped = reason, DryRun = testMode, Reports = {} }
		return {}
	end
	local current = progression
	if current == nil then
		log:Warn("GrantMatchRewards called before Init; ignored")
		return skipped("NotReady")
	end
	local matchId, settings, source = currentMatch()
	if RewardPolicy.isNoRewardsMatch(results, matchId, settings) then
		log:Info("match %s is a NoRewards match (tests/practice): no XP or currency granted", tostring(matchId))
		return skipped("NoRewards")
	end
	-- Chat 24B (security L1): custom-lobby and test matches grant nothing (RewardPolicy).
	local matchSource = RewardPolicy.sourceOf(results, matchId, source)
	if RewardPolicy.isUnrewardedSource(matchSource) then
		log:Info("match %s is a %s match: no XP, currency or stats granted", tostring(results.MatchId), tostring(matchSource))
		return skipped(tostring(matchSource))
	end
	local dryRun = testMode
	table.clear(adminSkipped)
	local reports = current:GrantMatchRewards(results, { DryRun = dryRun })
	local admins: { string }? = nil
	if #adminSkipped > 0 then -- (admin dashboard 2026-10-14, D6 A)
		admins = table.clone(adminSkipped)
		log:Info("match %s: no rewards for %s (admin powers used this round)", tostring(resultsId), table.concat(adminSkipped, ", "))
		table.clear(adminSkipped)
	end
	lastGrant = { MatchId = resultsId, Skipped = nil, DryRun = dryRun, Reports = table.clone(reports), AdminSkipped = admins }
	if not dryRun and resultsId ~= nil then -- (weekly quests) what each player was actually paid
		for _, report in reports do
			if not report.Duplicate and report.DryRun ~= true then
				ProgressionService.Granted:Fire(report.Player, { MatchId = resultsId, Currency = report.Currency, Xp = report.Xp })
			end
		end
	end
	return reports
end

--[[
	(+, Chat 49) Diagnostics / live specs: what the last GrantMatchRewards call (MatchEnded or direct) did — its
	MatchId, its reports (each with Share and PlayedSeconds; test-mode dry runs included) or why it computed
	nothing (Skipped). nil before the first call. A copy: changing it changes nothing.
]]
function ProgressionService:GetLastGrant(): LastGrant?
	local last = lastGrant
	if last == nil then
		return nil
	end
	return {
		MatchId = last.MatchId,
		Skipped = last.Skipped,
		DryRun = last.DryRun,
		Reports = table.clone(last.Reports),
		AdminSkipped = if last.AdminSkipped then table.clone(last.AdminSkipped) else nil,
	}
end

--[[
	(+, Chat 09B) Tests only: while on, every grant (MatchEnded or direct) is a dry run: the reports
	are computed from each profile view and nothing is written, synced, sent or saved, so live
	specs never change a real (Studio) profile. Turning it off forgets the previewed MatchIds.
]]
function ProgressionService:SetTestMode(enabled: boolean)
	if type(enabled) ~= "boolean" then
		error("ProgressionService:SetTestMode: enabled must be a boolean", 2)
	end
	if enabled ~= testMode then
		log:Info("test mode %s", if enabled then "ON: grants are dry runs (profiles unchanged)" else "OFF")
	end
	testMode = enabled
	local current = progression
	if not enabled and current ~= nil then
		current:ForgetDryRuns()
	end
end

-- (+, Chat 09B)
function ProgressionService:IsTestMode(): boolean
	return testMode
end

return ProgressionService
