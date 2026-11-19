--!strict
--[[
	Data/AdminRewards (admin dashboard 2026-10-14, match helper; reference/admin_dashboard PLAN §11 D6 A): an admin who
	used a power in the round earns no XP, coins, stats or quest progress for it.
	* RewardPolicy.isAdminRound / withoutAdmins (what ProgressionService's grant and QuestService use) with
	  AdminService.Powers.UsedThisRound: a power switched on this round, or one still on, counts; ResetRound (every
	  MatchStarted) forgets powers already switched off.
	* Progression end to end (Data.Support's ProfileManager on a MockDataStore) with ProgressionService's resolver
	  wrapping: the admin's row is skipped like a bot's (no XP, coins, stats, RecentMatches or RewardGranted), the other
	  player is paid exactly as without the rule; without a power nothing changes.
	Powers is reset around every test; fake players get the two attribute methods Powers writes through.
]]

local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local Inventory = require(Services.InventoryService.Inventory)
local Progression = require(Services.ProgressionService.Progression)
local RewardPolicy = require(Services.ProgressionService.RewardPolicy)
local Powers = require(Services.AdminService.Powers)
local Support = require(script.Parent.Support)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local ALPHA_WINS = { Kind = "Team", TeamId = 1, Reason = "Most turf" }

local function combatant(id: number, teamId: number, kills: number, deaths: number, turf: number): any
	return {
		CombatantId = id,
		TeamId = teamId,
		Score = 0,
		Kills = kills,
		Deaths = deaths,
		Assists = 0,
		TurfPoints = turf,
		Medals = {},
	}
end

local function results(matchId: string): any
	return {
		MatchId = matchId,
		ModeId = "TurfWar",
		MapId = "SpecArena",
		DurationPlayed = 180,
		Winner = ALPHA_WINS,
		Teams = { { TeamId = 1, Score = 0.55, TurfFraction = 0.55 }, { TeamId = 2, Score = 0.45, TurfFraction = 0.45 } },
		Combatants = {
			combatant(1, 1, 5, 2, 900),
			combatant(2, 2, 1, 4, 300),
			combatant(3, 1, 9, 0, 2000), -- a bot
		},
	}
end

-- Powers writes Player attributes ("Admin" .. name) and reads CombatantId: give a fake player both methods.
local function attributable(player: any): any
	local attributes: { [string]: any } = {}
	player.SetAttribute = function(_self: any, name: string, value: any)
		attributes[name] = value
	end
	player.GetAttribute = function(_self: any, name: string): any
		return attributes[name]
	end
	return player
end

-- (review fix 2026-10-14) only IsAdmin players lose rewards for a power
local function asAdmin(player: any): any
	attributable(player)
	player:SetAttribute("IsAdmin", true)
	return player
end

return function(t: TestKit.Context)
	t.beforeEach(function()
		Powers._Reset()
	end)

	t.afterEach(function()
		Powers._Reset()
	end)

	t.describe("RewardPolicy.isAdminRound", function()
		t.it("false without a power, true once one was switched on this round", function()
			local admin = asAdmin(Support.fakePlayer(501, "Admin"))
			t.expect(RewardPolicy.isAdminRound(admin, Powers.UsedThisRound)).toBe(false)
			Powers.SetForPlayer(admin, "InfInk", true)
			t.expect(RewardPolicy.isAdminRound(admin, Powers.UsedThisRound)).toBe(true)
		end)

		t.it("switched off again: still this round; a new round (ResetRound) forgets it", function()
			local admin = asAdmin(Support.fakePlayer(502, "Admin"))
			Powers.SetForPlayer(admin, "Speed", 2)
			Powers.SetForPlayer(admin, "Speed", 1) -- 1 = off
			t.expect(RewardPolicy.isAdminRound(admin, Powers.UsedThisRound)).toBe(true)
			Powers.ResetRound()
			t.expect(RewardPolicy.isAdminRound(admin, Powers.UsedThisRound)).toBe(false)
		end)

		t.it("a power still on at the round start counts against the new round", function()
			local admin = asAdmin(Support.fakePlayer(503, "Admin"))
			Powers.SetForPlayer(admin, "FastRespawn", true)
			Powers.ResetRound()
			t.expect(RewardPolicy.isAdminRound(admin, Powers.UsedThisRound)).toBe(true)
		end)

		t.it("no rule, no player, an error or a non-true answer: false", function()
			local player = Support.fakePlayer(504, "P")
			t.expect(RewardPolicy.isAdminRound(player, nil)).toBe(false)
			t.expect(RewardPolicy.isAdminRound(nil, function()
				return true
			end)).toBe(false)
			t.expect(RewardPolicy.isAdminRound(player, function(): boolean
				error("boom")
			end)).toBe(false)
			t.expect(RewardPolicy.isAdminRound(player, function(): any
				return "yes"
			end)).toBe(false)
		end)

		t.it("(audit 2026-11-12, D3) a non-admin given a power earns nothing either; watching (Spectate) isn't a power", function()
			local target = attributable(Support.fakePlayer(507, "Target"))
			Powers.SetForPlayer(target, "InfInk", true)
			t.expect(RewardPolicy.isAdminRound(target, Powers.UsedThisRound)).toBe(true)
			local watcher = asAdmin(Support.fakePlayer(508, "Watcher"))
			Powers.SetForPlayer(watcher, "Spectate", "507")
			t.expect(RewardPolicy.isAdminRound(watcher, Powers.UsedThisRound)).toBe(false)
			Powers.SetForPlayer(watcher, "InfInk", true)
			t.expect(RewardPolicy.isAdminRound(watcher, Powers.UsedThisRound)).toBe(true)
		end)

		t.it("withoutAdmins passes everyone else through and names the skipped", function()
			local admin = asAdmin(Support.fakePlayer(505, "Admin"))
			local other = attributable(Support.fakePlayer(506, "Other"))
			local byId: { [number]: any } = { [1] = admin, [2] = other }
			local skipped: { string } = {}
			local resolve = RewardPolicy.withoutAdmins(function(id: number): any
				return byId[id]
			end, Powers.UsedThisRound, skipped)
			t.expect(resolve(1)).toBe(admin)
			t.expect(resolve(2)).toBe(other)
			t.expect(resolve(3)).toBeNil()
			t.expect(skipped).toEqual({})
			Powers.SetForPlayer(admin, "God", true)
			t.expect(resolve(1)).toBeNil()
			t.expect(resolve(2)).toBe(other)
			t.expect(skipped).toEqual({ "Admin" })
		end)
	end)

	t.describe("the round's rewards (Progression)", function()
		local function setup()
			local server = Support.harness()
			local sent: { { Player: any, Payload: any } } = {}
			local data = Support.dataAdapter(server.Manager, nil, {})
			local inventory = Inventory.new({ Data = data })
			local byCombatant: { [number]: any } = {}
			local skipped: { string } = {}
			local progression = Progression.new({
				Data = data,
				-- as ProgressionService:Init wires it
				ResolvePlayer = RewardPolicy.withoutAdmins(function(combatantId: number): any
					return byCombatant[combatantId]
				end, Powers.UsedThisRound, skipped),
				SyncUnlocks = function(player: any)
					inventory:SyncUnlocks(player)
				end,
				SendReward = function(player: any, payload: any)
					table.insert(sent, { Player = player, Payload = payload })
				end,
				Log = Support.recordingLogger(server.Logs),
			})
			local alpha, alphaProfile = Support.load(server, 101, "Alpha")
			local bravo, bravoProfile = Support.load(server, 102, "Bravo")
			byCombatant[1] = asAdmin(alpha)
			byCombatant[2] = attributable(bravo)
			return {
				Progression = progression,
				Alpha = alpha,
				AlphaProfile = alphaProfile,
				Bravo = bravo,
				BravoProfile = bravoProfile,
				Sent = sent,
				Skipped = skipped,
			}
		end

		t.it("without a power nothing changes: both players are paid as before", function()
			local env = setup()
			local reports = env.Progression:GrantMatchRewards(results("m-1"))
			t.expect(#reports).toBe(2)
			t.expect(env.AlphaProfile.Data.TotalXp).toBe(1200 + 900 + 5 * 40)
			t.expect(env.BravoProfile.Data.TotalXp).toBe(500 + 300 + 40)
			t.expect(#env.Sent).toBe(2)
			t.expect(env.Skipped).toEqual({})
		end)

		t.it("an admin who used a power gets nothing (XP, coins, stats, history, RewardGranted); the other is paid", function()
			local env = setup()
			local alphaBefore = table.clone(env.AlphaProfile.Data.Stats or {})
			local currencyBefore = env.AlphaProfile.Data.Currency
			Powers.SetForPlayer(env.Alpha, "OneShot", true)
			local reports = env.Progression:GrantMatchRewards(results("m-2"))
			t.expect(#reports).toBe(1)
			t.expect(reports[1].Player).toBe(env.Bravo)
			local alpha = env.AlphaProfile.Data
			t.expect(alpha.TotalXp or 0).toBe(0)
			t.expect(alpha.Currency).toBe(currencyBefore)
			t.expect(alpha.Stats).toEqual(alphaBefore)
			t.expect(alpha.RecentMatchIds == nil or #alpha.RecentMatchIds == 0).toBe(true)
			t.expect(#env.Sent).toBe(1)
			t.expect(env.Sent[1].Player).toBe(env.Bravo)
			t.expect(env.BravoProfile.Data.TotalXp).toBe(500 + 300 + 40)
			t.expect(env.Skipped).toEqual({ "Alpha" })
		end)

		t.it("the next round with every power off pays the admin again", function()
			local env = setup()
			Powers.SetForPlayer(env.Alpha, "BigInk", true)
			env.Progression:GrantMatchRewards(results("m-3"))
			t.expect(env.AlphaProfile.Data.TotalXp or 0).toBe(0)
			Powers.SetForPlayer(env.Alpha, "BigInk", false)
			Powers.ResetRound() -- MatchStarted
			local reports = env.Progression:GrantMatchRewards(results("m-4"))
			t.expect(#reports).toBe(2)
			t.expect(env.AlphaProfile.Data.TotalXp).toBe(1200 + 900 + 5 * 40)
		end)
	end)
end
