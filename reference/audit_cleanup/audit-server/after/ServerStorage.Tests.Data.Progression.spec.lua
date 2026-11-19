--!strict
-- ProgressionService/Progression: GrantMatchRewards end to end on a ProfileManager + MockDataStore
-- (XP, level-ups with unlocks, currency, stats, RewardGranted, idempotency, bots) (Chat 20).

local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local Inventory = require(Services.InventoryService.Inventory)
local Progression = require(Services.ProgressionService.Progression)
local Support = require(script.Parent.Support)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local function matchResults(matchId: string, winner: any, combatants: { any }): any
	return {
		MatchId = matchId,
		ModeId = "TurfWar",
		MapId = "SpecArena",
		DurationPlayed = 180,
		Winner = winner,
		Teams = { { TeamId = 1, Score = 0.55, TurfFraction = 0.55 }, { TeamId = 2, Score = 0.45, TurfFraction = 0.45 } },
		Combatants = combatants,
	}
end

local function combatant(id: number, teamId: number, kills: number, deaths: number, turf: number, medals: { string }?): any
	return {
		CombatantId = id,
		TeamId = teamId,
		Score = 0,
		Kills = kills,
		Deaths = deaths,
		Assists = 0,
		TurfPoints = turf,
		Medals = medals or {},
	}
end

local ALPHA_WINS = { Kind = "Team", TeamId = 1, Reason = "Most turf" }

return function(t: TestKit.Context)
	local function setup()
		local server = Support.harness()
		local sent: { { Player: any, Payload: any } } = {}
		local saves: { any } = {}
		local data = Support.dataAdapter(server.Manager, nil, saves)
		local inventory = Inventory.new({ Data = data })
		local byCombatant: { [number]: any } = {}
		local progression = Progression.new({
			Data = data,
			ResolvePlayer = function(combatantId: number)
				return byCombatant[combatantId]
			end,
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
		byCombatant[1] = alpha
		byCombatant[2] = bravo
		-- combatant 3 is a bot: ResolvePlayer returns nil
		return {
			Server = server,
			Progression = progression,
			Alpha = alpha,
			AlphaProfile = alphaProfile,
			Bravo = bravo,
			BravoProfile = bravoProfile,
			Sent = sent,
			Saves = saves,
			ByCombatant = byCombatant,
		}
	end

	local function standardResults(matchId: string, winner: any?): any
		return matchResults(matchId, winner or ALPHA_WINS, {
			combatant(1, 1, 5, 2, 900, { "TurfKing" }),
			combatant(2, 2, 1, 4, 300),
			combatant(3, 1, 9, 0, 2000), -- bot
		})
	end

	t.describe("GrantMatchRewards", function()
		t.it("grants the winner XP, a level-up, currency and stats", function()
			local env = setup()
			local reports = env.Progression:GrantMatchRewards(standardResults("m-1"))
			t.expect(#reports).toBe(2)
			local data = env.AlphaProfile.Data
			-- 1200 + 900 + 5 * 40 = 2300 -> level 2 with 1150 left over (needed 1150)
			t.expect(data.Level).toBe(2)
			t.expect(data.Xp).toBe(1150)
			t.expect(data.TotalXp).toBe(2300)
			-- 200 + 900 * 0.05 + 5 * 5 + 1 medal * 20 = 290, + 150 for the level-up
			t.expect(data.Currency).toBe(440)
			t.expect(data.Stats).toEqual({ Matches = 1, Wins = 1, Kills = 5, Deaths = 2, TurfInked = 900 })
			t.expect(data.Medals).toEqual({ TurfKing = 1 })
			t.expect(data.RecentMatchIds).toEqual({ "m-1" })
			-- (wave H) levels never grant weapons any more: the shop sells them; the starter copies stay
			t.expect(Support.copies(data)).toEqual({ "InkAK#0", "InkGrenade#0", "InkPistol#0" })
		end)

		t.it("grants the losers their XP without a win", function()
			local env = setup()
			env.Progression:GrantMatchRewards(standardResults("m-1"))
			local data = env.BravoProfile.Data
			t.expect(data.Level).toBe(1)
			t.expect(data.Xp).toBe(500 + 300 + 40)
			t.expect(data.Currency).toBe(80 + 15 + 5)
			t.expect(data.Stats).toEqual({ Matches = 1, Wins = 0, Kills = 1, Deaths = 4, TurfInked = 300 })
		end)

		t.it("sends RewardGranted with the XP breakdown and requests saves", function()
			local env = setup()
			env.Progression:GrantMatchRewards(standardResults("m-1"))
			t.expect(#env.Sent).toBe(2)
			local alpha = env.Sent[1]
			t.expect(alpha.Player).toBe(env.Alpha)
			t.expect(alpha.Payload).toEqual({
				MatchId = "m-1", -- (audit 2026-11-12, client_ui_hud#9)
				Xp = 2300,
				Currency = 440,
				Lines = {
					{ Label = "Win", Amount = 1200 },
					{ Label = "Turf", Amount = 900 },
					{ Label = "Splats", Amount = 200 },
				},
				LeveledUp = true,
			})
			t.expect(env.Sent[2].Payload.LeveledUp).toBe(false)
			t.expect(env.Saves).toEqual({ env.Alpha, env.Bravo })
		end)

		t.it("pays a draw half the win base to both teams", function()
			local env = setup()
			env.Progression:GrantMatchRewards(standardResults("m-draw", { Kind = "Draw", Reason = "Exact tie" }))
			t.expect(env.AlphaProfile.Data.TotalXp).toBe(600 + 900 + 200)
			t.expect(env.BravoProfile.Data.TotalXp).toBe(600 + 300 + 40)
			t.expect(env.AlphaProfile.Data.Stats.Wins).toBe(0)
		end)

		t.it("never grants the same match twice", function()
			local env = setup()
			env.Progression:GrantMatchRewards(standardResults("m-1"))
			local before = env.AlphaProfile.Data.TotalXp
			local reports = env.Progression:GrantMatchRewards(standardResults("m-1"))
			t.expect(#reports).toBe(2)
			t.expect(reports[1].Duplicate).toBe(true)
			t.expect(env.AlphaProfile.Data.TotalXp).toBe(before)
			t.expect(env.AlphaProfile.Data.Stats.Matches).toBe(1)
			t.expect(#env.Sent).toBe(2) -- nothing new sent
			env.Progression:GrantMatchRewards(standardResults("m-2"))
			t.expect(env.AlphaProfile.Data.Stats.Matches).toBe(2)
		end)

		t.it("levels up across many levels from one big match and unlocks the free cosmetics on the way", function()
			local env = setup()
			env.Progression:GrantMatchRewards(matchResults("m-big", ALPHA_WINS, { combatant(1, 1, 0, 0, 25000) }))
			local data = env.AlphaProfile.Data
			-- 1200 + 20000 (turf cap) = 21200 XP -> level 9 with 2200 left
			t.expect(data.Level).toBe(9)
			t.expect(data.Xp).toBe(2200)
			t.expect(#Support.copies(data)).toBe(3) -- (wave H) weapons are bought, never level unlocks
			t.expect(table.find(data.OwnedCosmetics, "SurfWetsuit")).never.toBeNil()
			-- 200 + 20000 * 0.05 + 8 level-ups * 150
			t.expect(data.Currency).toBe(200 + 1000 + 8 * 150)
		end)

		t.it("skips bots, unknown combatants, duplicates and malformed entries", function()
			local env = setup()
			local reports = env.Progression:GrantMatchRewards(matchResults("m-3", ALPHA_WINS, {
				combatant(3, 1, 1, 1, 10), -- bot
				combatant(99, 1, 1, 1, 10), -- unknown
				"garbage",
				{ CombatantId = "1" },
				combatant(1, 1, 1, 0, 10),
				combatant(1, 1, 50, 0, 5000), -- duplicate entry for the same player
			}))
			t.expect(#reports).toBe(1)
			t.expect(reports[1].Player).toBe(env.Alpha)
			t.expect(env.AlphaProfile.Data.Stats.Kills).toBe(1)
		end)

		t.it("ignores malformed results and players without a loaded profile", function()
			local env = setup()
			t.expect(env.Progression:GrantMatchRewards(nil)).toEqual({})
			t.expect(env.Progression:GrantMatchRewards({ MatchId = "x" })).toEqual({})
			env.Server.Manager:ReleaseAsync(env.Bravo, "Leave")
			local reports = env.Progression:GrantMatchRewards(standardResults("m-4"))
			t.expect(#reports).toBe(1)
			t.expect(reports[1].Player).toBe(env.Alpha)
		end)

		-- (Chat 49) MatchService's time-played fields on a row.
		local function timed(row: any, participation: number, seconds: number): any
			row.Participation = participation
			row.PlayedSeconds = seconds
			return row
		end

		t.it("(Chat 49) a late deployer gets the base scaled by the share it played; payload, profile and history agree", function()
			local env = setup()
			local reports = env.Progression:GrantMatchRewards(matchResults("m-late", ALPHA_WINS, {
				timed(combatant(1, 1, 5, 2, 900, { "TurfKing" }), 0.25, 150), -- deployed with 2:30 left of 10:00
				timed(combatant(2, 2, 1, 4, 300), 1, 600), -- the whole round
			}))
			t.expect(#reports).toBe(2)
			local alpha = reports[1]
			t.expect(alpha.Share).toBe(0.25)
			t.expect(alpha.PlayedSeconds).toBe(150)
			-- 1200 * 0.25 = 300 + 900 turf + 5 * 40 = 1400 XP -> level 2 (1150) with 250 left;
			-- coins 200 * 0.25 + 45 + 25 + 20 = 140, + 150 for the level-up
			t.expect(alpha.Xp).toBe(1400)
			t.expect(alpha.Currency).toBe(290)
			local data = env.AlphaProfile.Data
			t.expect(data.TotalXp).toBe(1400)
			t.expect({ data.Level, data.Xp }).toEqual({ 2, 250 })
			t.expect(data.Currency).toBe(290)
			t.expect(env.Sent[1].Payload).toEqual({
				MatchId = "m-late", -- (audit 2026-11-12, client_ui_hud#9)
				Xp = 1400,
				Currency = 290,
				Lines = {
					{ Label = "Win", Amount = 300 },
					{ Label = "Turf", Amount = 900 },
					{ Label = "Splats", Amount = 200 },
				},
				LeveledUp = true,
			})
			t.expect(data.RecentMatches[1].Xp).toBe(1400)
			t.expect(data.RecentMatches[1].Currency).toBe(290)
			-- the whole round: the numbers of "grants the losers their XP without a win"
			t.expect(reports[2].Share).toBe(1)
			t.expect(env.BravoProfile.Data.Xp).toBe(500 + 300 + 40)
			t.expect(env.BravoProfile.Data.Currency).toBe(80 + 15 + 5)
		end)

		t.it("(Chat 49) SPAWN in the last seconds: no base, only what was earned", function()
			local env = setup()
			local reports = env.Progression:GrantMatchRewards(matchResults("m-last", ALPHA_WINS, {
				timed(combatant(1, 1, 1, 0, 0), 2 / 600, 2),
			}))
			t.expect(reports[1].Share).toBe(0)
			t.expect(reports[1].Xp).toBe(40) -- one splat
			t.expect(reports[1].Currency).toBe(5)
			t.expect(env.Sent[1].Payload.Lines[1]).toEqual({ Label = "Win", Amount = 0 })
			t.expect(env.AlphaProfile.Data.TotalXp).toBe(40)
		end)

		t.it("(Chat 49) a test-mode dry run reports the same scaled numbers and applies nothing", function()
			local env = setup()
			local reports = env.Progression:GrantMatchRewards(matchResults("m-dry-late", ALPHA_WINS, {
				timed(combatant(1, 1, 5, 2, 900, { "TurfKing" }), 0.25, 150),
			}), { DryRun = true })
			t.expect(reports[1].DryRun).toBe(true)
			t.expect(reports[1].Share).toBe(0.25)
			t.expect(reports[1].Xp).toBe(1400)
			t.expect(reports[1].Currency).toBe(290)
			t.expect(env.AlphaProfile.Data.TotalXp).toBe(0)
			t.expect(#env.Sent).toBe(0)
		end)

		t.it("never touches anything but progression fields", function()
			local env = setup()
			local before = table.clone(env.AlphaProfile.Data)
			env.Progression:GrantMatchRewards(standardResults("m-5"))
			local after = env.AlphaProfile.Data
			t.expect(after.Settings).toEqual(before.Settings)
			t.expect(after.Loadouts).toEqual(before.Loadouts)
			t.expect(after.Inventory).toEqual(before.Inventory)
			t.expect(after.CreatedAt).toBe(before.CreatedAt)
		end)
	end)
end
