--!strict
-- Ranked wiring: config invariants, ranked playlists, remotes and the RankedService unit.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local Tiers = require(ReplicatedStorage.Shared.Ranked.Tiers)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

return function(t: TestKit.Context)
	t.describe("Ranked structure", function()
		t.it("keeps RankedConfig consistent and frozen", function()
			t.expect(table.isfrozen(RankedConfig)).toBe(true)
			local tiers = RankedConfig.Tiers
			t.expect(#tiers).toBeGreaterThanOrEqual(2)
			for index, tier in tiers do
				if index < #tiers then
					t.expect(tier.Divisions).toBe(3)
				else
					t.expect(tier.Divisions).toBe(1) -- open-ended top tier
				end
			end
			t.expect(RankedConfig.Placement.MaxTier < #tiers).toBe(true)
			local cooldowns = RankedConfig.Abandon.Cooldowns
			for index = 2, #cooldowns do
				t.expect(cooldowns[index]).toBeGreaterThan(cooldowns[index - 1])
			end
			t.expect(RankedConfig.Margin.MinFactor <= 1 and RankedConfig.Margin.MaxFactor >= 1).toBe(true)
			t.expect(RankedConfig.Party.MaxSize <= QueueConfig.Party.MaxSize).toBe(true)
			local names = require(ServerScriptService.Server.Services.RankedService.RankedStoreNames) -- (audit 2026-11-12, shared#47) server only
			t.expect(names.KeyPrefix).never.toBe(names.StudioKeyPrefix)
			t.expect(RankedConfig.Storage.StudioMode).toBe("Mock")
			-- the ladder mapping puts a brand-new rating in the middle of the ladder
			local placed = Tiers.placeFromRating(RankedConfig.Rating.Initial.Rating)
			t.expect(placed.Tier).toBe(3)
		end)

		t.it("offers ranked 4v4 playlists for Turf War and a kill mode, humans only", function()
			local ranked: { string } = {}
			for id, playlist in QueueConfig.Playlists do
				if playlist.Ranked then
					table.insert(ranked, id)
					t.expect(playlist.Kind).toBe("Ranked")
					t.expect(playlist.Queueable).toBe(RankedConfig.Enabled ~= false) -- (audit 2026-11-13, round 4: Remove Ranked) follows the switch
					t.expect(playlist.TeamCount).toBe(2)
					t.expect(playlist.TeamSize).toBe(4)
					t.expect(playlist.MaxPlayers).toBe(8)
					t.expect(playlist.MaxPartySize <= RankedConfig.Party.MaxSize).toBe(true)
					-- Chat 21's formation needs a full lobby of humans before it could ever start one
					for _, stage in playlist.SearchExpansion do
						t.expect(stage.MinHumansFraction).toBe(1)
					end
					if playlist.StudioOnly then
						t.expect(string.sub(id, 1, 3)).toBe("Dev") -- bot-filled sandbox testing only
					else
						t.expect(playlist.BotFill).toBe(false) -- real ranked: humans only
					end
				end
			end
			table.sort(ranked)
			t.expect(ranked).toEqual({ "DevRanked", "RankedTeamDeathmatch", "RankedTurfWar" })
			t.expect(QueueConfig.Playlists.RankedTurfWar.ModeId).toBe("TurfWar")
			t.expect(QueueConfig.Playlists.RankedTeamDeathmatch.ModeId).toBe("TeamDeathmatch")
			t.expect(QueueConfig.Playlists.DevRanked.StudioOnly).toBe(true)
			t.expect(QueueConfig.Playlists.DevRanked.BotFill).toBe(true)
		end)

		t.it("registers the ranked remotes as reliable server-to-client messages", function()
			for _, name in { "RankedStatus", "RankedLeaderboard" } do
				local definition = Remotes[name]
				t.expect(definition).never.toBeNil()
				t.expect(definition.Direction).toBe("ServerToClient")
				t.expect(definition.Reliability).toBe("Reliable")
				t.expect(definition.Owner).toBe("RankedService")
				t.expect(definition.Payload).toBe(name)
			end
		end)

		t.it("declares the RankedService unit with its dependencies", function()
			local unit = require(ServerScriptService.Server.Services.RankedService) :: any
			t.expect(unit.Name).toBe("RankedService")
			t.expect(unit.Dependencies).toEqual({
				"DataService",
				"MatchService",
				"MatchmakingService",
				"PartyService",
				"QueueService",
				"SecurityService",
			})
			for _, name in { "StatusChanged", "MatchFormed", "ResultApplied", "MatchResolved", "AbandonApplied", "SeasonRewardEarned" } do
				t.expect(type(unit[name])).toBe("table")
			end
		end)
	end)
end
