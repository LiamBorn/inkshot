--!strict
-- (Chat 27B) Profile schema v2: the v1 -> v2 migration (RecentMatches, OnboardingDone for veterans),
-- DataService/MatchHistory (bounded, sanitised summaries) and ProgressionService recording every
-- rewarded match in ProfileView.RecentMatches (newest first) on a ProfileManager + MockDataStore.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local Services = ServerScriptService.Server.Services
local MatchHistory = require(Services.DataService.MatchHistory)
local Migrations = require(Services.DataService.Migrations)
local ProfileSchema = require(Services.DataService.ProfileSchema)
local Progression = require(Services.ProgressionService.Progression)
local ProfileV1 = require(script.Parent.Fixtures.ProfileV1)
local Support = require(script.Parent.Support)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local NOW = 1700000000
local ENDED_AT = 1700001234
local ALPHA_WINS = { Kind = "Team", TeamId = 1, Reason = "Most turf" }

local function results(matchId: string?, mapId: string?): any
	return {
		MatchId = matchId,
		ModeId = "TurfWar",
		MapId = mapId or "TidewaterPlaza",
		DurationPlayed = 180,
		Winner = ALPHA_WINS,
		Teams = { { TeamId = 1, Score = 0.6, TurfFraction = 0.6 }, { TeamId = 2, Score = 0.4, TurfFraction = 0.4 } },
		Combatants = {
			{ CombatantId = 1, TeamId = 1, Score = 0, Kills = 4, Deaths = 2, Assists = 0, TurfPoints = 812.6, Medals = {} },
			{ CombatantId = 2, TeamId = 2, Score = 0, Kills = 1, Deaths = 5, Assists = 0, TurfPoints = 300, Medals = {} },
			{ CombatantId = 3, TeamId = 2, Score = 0, Kills = 9, Deaths = 0, Assists = 0, TurfPoints = 999, Medals = {} }, -- bot
		},
	}
end

local function summary(matchId: string, endedAt: number?): any
	return {
		MatchId = matchId,
		ModeId = "TurfWar",
		MapId = "SpecArena",
		Result = "Win",
		Xp = 1500,
		Currency = 250,
		Turf = 300,
		Kills = 2,
		Deaths = 1,
		EndedAt = endedAt or ENDED_AT,
	}
end

return function(t: TestKit.Context)
	local function setup()
		local server = Support.harness()
		local data = Support.dataAdapter(server.Manager, nil, {})
		local byCombatant: { [number]: any } = {}
		local progression = Progression.new({
			Data = data,
			ResolvePlayer = function(combatantId: number)
				return byCombatant[combatantId]
			end,
			Log = Support.recordingLogger(server.Logs),
			Now = function()
				return ENDED_AT
			end,
		})
		local alpha = Support.load(server, 201, "Alpha")
		local bravo = Support.load(server, 202, "Bravo")
		byCombatant[1] = alpha
		byCombatant[2] = bravo
		return { Server = server, Progression = progression, Alpha = alpha, Bravo = bravo }
	end

	t.describe("migration v1 -> v2", function()
		t.it("adds an empty history and keeps everything else", function()
			local result = Migrations.run(ProfileV1(), { Now = NOW })
			t.expect(result.Error).toBeNil()
			t.expect(result.FromVersion).toBe(1)
			-- v1 -> v2 -> v3 (Ivory arsenal ids) -> v4 (wave H inventory) -> v5 (weapon showroom store, 2026-10-08)
			-- -> v6 (weekly quests, 2026-10-10) -> v7 (titles, 2026-10-12) -> v8 (skin crates, 2026-10-12)
			-- -> v9 (weapons screen, 2026-10-13) -> v10 (the Inventory, 2026-10-13)
			-- -> v11 (Equip frame v2, 2026-10-14) -> v12 (key rebinding, 2026-10-15) -> v13 (version only, 2026-11-06)
			-- -> v14 (version only: the purchase log, audit 2026-11-13, decision 1)
			-- -> v15 (version only: the ranked record, audit 2026-11-13, decision 6)
			t.expect(result.ToVersion).toBe(15)
			local data = result.Data
			t.expect(data.SchemaVersion).toBe(15)
			t.expect(data.RecentMatches).toEqual({})
			local v1 = ProfileV1()
			for _, key in { "Level", "Xp", "TotalXp", "Currency", "Stats", "Medals", "RecentMatchIds", "Logins" } do
				t.expect(data[key]).toEqual(v1[key])
			end
			-- v2 -> v3 renamed the Ivory arsenal ids; v3 -> v4 made them copies (level 3: + Ink Pistol, + the
			-- grenade) and moved the loadout (the hidden Swell Roller leaves Primary to the Ink AK)
			local owned: { string } = {}
			for index = 1, data.Inventory.NextId - 1 do
				table.insert(owned, data.Inventory.Items["i" .. index].ItemId)
			end
			t.expect(owned).toEqual({ "InkAK", "InkPistol", "SwellRoller", "InkBurstRifle", "InkGrenade" })
			t.expect(data.Loadouts[1].Primary).toBe("InkAK")
			t.expect(data.Loadouts[1].Special).toBe("InkTempest")
			t.expect(data.OwnedWeapons).toBeNil()
			t.expect(data.Settings.FieldOfView).toBe(90)
			t.expect(data.Settings.ToggleSquid).toBe(true)
		end)

		t.it("marks players who finished a match as done with the first-time tips", function()
			t.expect(Migrations.run(ProfileV1(9), { Now = NOW }).Data.Settings.OnboardingDone).toBe(true)
			t.expect(Migrations.run(ProfileV1(0), { Now = NOW }).Data.Settings.OnboardingDone).toBe(false)
			local kept = ProfileV1(9)
			kept.Settings.OnboardingDone = false -- already present: never overwritten
			t.expect(Migrations.run(kept, { Now = NOW }).Data.Settings.OnboardingDone).toBe(false)
		end)

		t.it("never modifies its input and gives a valid profile with the new settings' defaults", function()
			local input = ProfileV1()
			local loaded = ProfileSchema.load(input, NOW)
			t.expect(input).toEqual(ProfileV1())
			t.expect(loaded.Error).toBeNil()
			t.expect(loaded.Migrated).toBe(true)
			t.expect(loaded.FromVersion).toBe(1)
			local data = loaded.Data :: ProfileSchema.ProfileData
			local ok, why = ProfileSchema.validate(data)
			t.expect(why).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(data.Settings.UiVolume).toBe(0.85)
			t.expect(data.Settings.ColorblindInks).toBe(false)
			t.expect(data.Settings.OnboardingDone).toBe(true)
		end)

		t.it("saves v2 over a stored v1 profile with a backup of the original", function()
			local harness = Support.harness()
			harness.Store:Seed("Player_88", ProfileV1())
			local _, profile = Support.load(harness, 88)
			t.expect(profile.LoadOutcome).toBe("Migrated")
			t.expect(profile.FromVersion).toBe(1)
			t.expect((harness.Manager:SaveAsync(profile, "Manual", false))).toBe(true)
			local record = harness.Store:Peek("Player_88")
			t.expect(record.Profile.SchemaVersion).toBe(15) -- (audit 2026-11-13, decision 6) the chain ends at v15
			t.expect(record.Profile.RecentMatches).toEqual({})
			t.expect(record.MigrationBackup.FromVersion).toBe(1)
			t.expect(record.MigrationBackup.Profile).toEqual(ProfileV1())
		end)
	end)

	t.describe("MatchHistory", function()
		t.it("sanitises summaries and refuses what cannot be one", function()
			local clean = MatchHistory.sanitize({
				MatchId = "m1",
				ModeId = "TurfWar",
				MapId = "SpecArena",
				Result = "Draw",
				Xp = 612.4,
				Currency = -5,
				Turf = 0 / 0,
				Kills = 3,
				Deaths = math.huge,
				EndedAt = 1700000000.7,
				Extra = "dropped",
			}) :: any
			t.expect(clean).toEqual({
				MatchId = "m1",
				ModeId = "TurfWar",
				MapId = "SpecArena",
				Result = "Draw",
				Xp = 612,
				Currency = 0,
				Turf = 0,
				Kills = 3,
				Deaths = 0,
				EndedAt = 1700000000,
			})
			local bad = summary("m2")
			bad.Result = "Victory"
			t.expect(MatchHistory.sanitize(bad)).toBeNil()
			local noMap = summary("m3")
			noMap.MapId = ""
			t.expect(MatchHistory.sanitize(noMap)).toBeNil()
			t.expect(MatchHistory.sanitize(nil)).toBeNil()
		end)

		t.it("keeps the newest first and at most RecentMatchesKept", function()
			t.expect(MatchHistory.Max).toBe(ProgressionConfig.RecentMatchesKept)
			local list = {}
			for index = 1, MatchHistory.Max + 3 do
				list = MatchHistory.push(list, summary("m" .. index, ENDED_AT + index))
			end
			t.expect(#list).toBe(MatchHistory.Max)
			t.expect(list[1].MatchId).toBe("m" .. (MatchHistory.Max + 3))
			t.expect(list[#list].MatchId).toBe("m4")
			t.expect((MatchHistory.validate(list))).toBe(true)
		end)

		t.it("repairs loaded lists and validates strictly", function()
			local repaired, changed = MatchHistory.repair({ summary("a"), { Nope = true }, summary("b") })
			t.expect(changed).toBe(true)
			t.expect(#repaired).toBe(2)
			local same, untouched = MatchHistory.repair({ summary("a") })
			t.expect(untouched).toBe(false)
			t.expect(same).toEqual({ summary("a") })
			local _, fromNil = MatchHistory.repair(nil)
			t.expect(fromNil).toBe(true)
			local extra = summary("x") :: any
			extra.Note = "hi"
			t.expect((MatchHistory.validate({ extra }))).toBe(false)
			local fraction = summary("y") :: any
			fraction.Kills = 1.5
			t.expect((MatchHistory.validate({ fraction }))).toBe(false)
			local long = {}
			for index = 1, MatchHistory.Max + 1 do
				table.insert(long, summary("z" .. index))
			end
			t.expect((MatchHistory.validate(long))).toBe(false)
			t.expect((MatchHistory.validate({ [2] = summary("gap") }))).toBe(false)
		end)
	end)

	t.describe("ProgressionService records matches", function()
		t.it("adds a summary per rewarded player, newest first, in the owner's view", function()
			local env = setup()
			local reports = env.Progression:GrantMatchRewards(results("match-1"))
			t.expect(#reports).toBe(2)
			local view = env.Server.Manager:GetView(env.Alpha) :: any
			t.expect(#view.RecentMatches).toBe(1)
			local entry = view.RecentMatches[1]
			t.expect(entry.MatchId).toBe("match-1")
			t.expect(entry.ModeId).toBe("TurfWar")
			t.expect(entry.MapId).toBe("TidewaterPlaza")
			t.expect(entry.Result).toBe("Win")
			t.expect(entry.Xp).toBe(reports[1].Xp)
			t.expect(entry.Currency).toBe(reports[1].Currency)
			t.expect(entry.Turf).toBe(813)
			t.expect(entry.Kills).toBe(4)
			t.expect(entry.Deaths).toBe(2)
			t.expect(entry.EndedAt).toBe(ENDED_AT)
			local bravo = env.Server.Manager:GetView(env.Bravo) :: any
			t.expect(bravo.RecentMatches[1].Result).toBe("Loss")

			env.Progression:GrantMatchRewards(results("match-2", "SpecArena"))
			view = env.Server.Manager:GetView(env.Alpha) :: any
			t.expect(#view.RecentMatches).toBe(2)
			t.expect(view.RecentMatches[1].MatchId).toBe("match-2")
			t.expect(view.RecentMatches[2].MatchId).toBe("match-1")
		end)

		t.it("never records a duplicate, a dry run or results without a MatchId", function()
			local env = setup()
			env.Progression:GrantMatchRewards(results("match-1"))
			env.Progression:GrantMatchRewards(results("match-1")) -- duplicate: skipped
			env.Progression:GrantMatchRewards(results("match-dry"), { DryRun = true })
			env.Progression:GrantMatchRewards(results(nil)) -- (audit 2026-11-13, Lows: server_meta#35) no MatchId: not rewarded
			local view = env.Server.Manager:GetView(env.Alpha) :: any
			t.expect(#view.RecentMatches).toBe(1)
			t.expect(view.RecentMatches[1].MatchId).toBe("match-1")
			t.expect(view.Stats.Matches).toBe(1) -- match-1 only: the id-less results pay nothing (audit 2026-11-13, Lows: server_meta#35)
		end)

		t.it("stays bounded over many matches and the profile stays valid", function()
			local env = setup()
			for index = 1, ProgressionConfig.RecentMatchesKept + 2 do
				env.Progression:GrantMatchRewards(results("match-" .. index))
			end
			local view = env.Server.Manager:GetView(env.Alpha) :: any
			t.expect(#view.RecentMatches).toBe(ProgressionConfig.RecentMatchesKept)
			t.expect(view.RecentMatches[1].MatchId).toBe("match-" .. (ProgressionConfig.RecentMatchesKept + 2))
			t.expect(view.Stats.Matches).toBe(ProgressionConfig.RecentMatchesKept + 2)
		end)
	end)
end
