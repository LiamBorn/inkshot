--!strict
-- Chat 09B test-reward rule: MatchSettings.NoRewards resolves through ModeService's registry and
-- reaches MatchContext.Settings; RewardPolicy skips the results of a running NoRewards match; the
-- ProgressionService test mode (Progression options.DryRun) computes reports from the profile view
-- and applies nothing (no profile write, unlock, RewardGranted or save), with duplicate detection.

local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local DummyMode = require(ServerScriptService.Server.Modes.DummyMode)
local ModeRegistry = require(Services.ModeService.ModeRegistry)
local Progression = require(Services.ProgressionService.Progression)
local RewardPolicy = require(Services.ProgressionService.RewardPolicy)
local DataSupport = require(script.Parent.Parent.Data.Support)
local MatchFakes = require(script.Parent.Support.MatchFakes)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local ALPHA_WINS = { Kind = "Team", TeamId = 1, Reason = "Most turf" }

local function results(matchId: string): any
	return {
		MatchId = matchId,
		ModeId = "TurfWar",
		MapId = "TestArena",
		DurationPlayed = 180,
		Winner = ALPHA_WINS,
		Teams = { { TeamId = 1, Score = 0.55, TurfFraction = 0.55 }, { TeamId = 2, Score = 0.45, TurfFraction = 0.45 } },
		Combatants = {
			{ CombatantId = 1, TeamId = 1, Score = 0, Kills = 5, Deaths = 2, Assists = 0, TurfPoints = 900, Medals = { "TurfKing" } },
			{ CombatantId = 2, TeamId = 2, Score = 0, Kills = 1, Deaths = 4, Assists = 0, TurfPoints = 300, Medals = {} },
		},
	}
end

return function(t: TestKit.Context)
	t.describe("MatchSettings.NoRewards", function()
		t.it("resolves to a boolean (default false) and rejects other types", function()
			local registry = ModeRegistry.new()
			registry:Register(DummyMode)
			local _, plain = registry:ResolveSettings({ ModeId = "Dummy", MapId = "TestArena" })
			t.expect(plain.NoRewards).toBe(false)
			local _, test = registry:ResolveSettings({ ModeId = "Dummy", MapId = "TestArena", NoRewards = true })
			t.expect(test.NoRewards).toBe(true)
			t.expect(function()
				registry:ResolveSettings({ ModeId = "Dummy", MapId = "TestArena", NoRewards = "yes" } :: any)
			end).toThrow("NoRewards must be a boolean")
		end)

		t.it("reaches the running match's settings", function()
			local h = MatchFakes.harness({ Combatants = { MatchFakes.combatant(1) } })
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap", NoRewards = true })
			local settings = h.Machine:GetMatchSettings() :: any
			t.expect(settings.NoRewards).toBe(true)
			t.expect((h.Machine:GetContext() :: any).Settings.NoRewards).toBe(true)
		end)
	end)

	t.describe("RewardPolicy", function()
		t.it("skips only the results of the running NoRewards match", function()
			local r = results("m-1")
			t.expect(RewardPolicy.isNoRewardsMatch(r, "m-1", { NoRewards = true })).toBe(true)
			t.expect(RewardPolicy.isNoRewardsMatch(r, "m-1", { NoRewards = false })).toBe(false)
			t.expect(RewardPolicy.isNoRewardsMatch(r, "m-1", {})).toBe(false)
			t.expect(RewardPolicy.isNoRewardsMatch(r, "m-2", { NoRewards = true })).toBe(false) -- another match
			t.expect(RewardPolicy.isNoRewardsMatch(r, nil, nil)).toBe(false) -- no match running
			t.expect(RewardPolicy.isNoRewardsMatch(nil, "m-1", { NoRewards = true })).toBe(false)
		end)
	end)

	t.describe("Progression dry run (ProgressionService test mode)", function()
		local function setup()
			local server = DataSupport.harness()
			local sent: { any } = {}
			local saves: { any } = {}
			local unlocks: { any } = {}
			local data = DataSupport.dataAdapter(server.Manager, nil, saves)
			local byCombatant: { [number]: any } = {}
			local progression = Progression.new({
				Data = data,
				ResolvePlayer = function(combatantId: number)
					return byCombatant[combatantId]
				end,
				SyncUnlocks = function(player: any)
					table.insert(unlocks, player)
				end,
				SendReward = function(player: any, payload: any)
					table.insert(sent, { Player = player, Payload = payload })
				end,
				Log = DataSupport.recordingLogger(server.Logs),
			})
			local alpha, alphaProfile = DataSupport.load(server, 101, "Alpha")
			local bravo = DataSupport.load(server, 102, "Bravo")
			byCombatant[1] = alpha
			byCombatant[2] = bravo
			return {
				Progression = progression,
				Alpha = alpha,
				AlphaProfile = alphaProfile,
				Sent = sent,
				Saves = saves,
				Unlocks = unlocks,
			}
		end

		t.it("reports what a grant would give and applies nothing", function()
			local env = setup()
			local before = table.clone(env.AlphaProfile.Data.Stats)
			local reports = env.Progression:GrantMatchRewards(results("m-dry"), { DryRun = true })
			t.expect(#reports).toBe(2)
			local alpha = reports[1]
			t.expect(alpha.Player).toBe(env.Alpha)
			t.expect(alpha.DryRun).toBe(true)
			t.expect(alpha.Duplicate).toBe(false)
			-- The same numbers as a real grant (Data/Progression spec): 1200 + 900 + 5 * 40 = 2300 XP,
			-- level 2, 290 + 150 (level-up) currency.
			t.expect(alpha.Outcome).toBe("Win")
			t.expect(alpha.Xp).toBe(2300)
			t.expect(alpha.LevelsGained).toBe(1)
			t.expect(alpha.Level).toBe(2)
			t.expect(alpha.Currency).toBe(440)
			local data = env.AlphaProfile.Data
			t.expect(data.Level).toBe(1)
			t.expect(data.Xp).toBe(0)
			t.expect(data.TotalXp).toBe(0)
			t.expect(data.Currency).toBe(0)
			t.expect(data.Stats).toEqual(before)
			t.expect(data.RecentMatchIds).toEqual({})
			t.expect(#env.Sent).toBe(0)
			t.expect(#env.Saves).toBe(0)
			t.expect(#env.Unlocks).toBe(0)
		end)

		t.it("reports a MatchId previewed before as a duplicate until the memo is cleared", function()
			local env = setup()
			env.Progression:GrantMatchRewards(results("m-dry"), { DryRun = true })
			local again = env.Progression:GrantMatchRewards(results("m-dry"), { DryRun = true })
			t.expect(again[1].Duplicate).toBe(true)
			t.expect(again[1].Xp).toBe(0)
			env.Progression:ForgetDryRuns()
			local fresh = env.Progression:GrantMatchRewards(results("m-dry"), { DryRun = true })
			t.expect(fresh[1].Duplicate).toBe(false)
			-- A real grant afterwards still applies (dry runs never mark the profile).
			local real = env.Progression:GrantMatchRewards(results("m-dry"))
			t.expect(real[1].DryRun).toBeNil()
			t.expect(real[1].Duplicate).toBe(false)
			t.expect(env.AlphaProfile.Data.Level).toBe(2)
		end)
	end)
end
