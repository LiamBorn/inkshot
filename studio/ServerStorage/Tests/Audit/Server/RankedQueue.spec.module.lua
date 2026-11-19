--!strict
-- Audit/Server (2026-11-12) server_match#2 + shared#38: ranked records live only in one server's memory while
-- RankedConfig.Storage.UseDataStores is off (the switch stays as it is), so a live server never offers a ranked queue
-- (MatchmakingService/QueueRules.availability: "PlaylistUnavailable"); Studio keeps ranked on its sandbox store.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)
local QueueRules = require(ServerScriptService.Server.Services.MatchmakingService.QueueRules)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

-- A phase 1 lobby with no rotation and a catalog that offers everything: only the storage rule can refuse.
local function context(changes: { [string]: any }?): QueueRules.Context
	local base: any = {
		IsMatchServer = false,
		RotationRuns = false,
		LauncherKind = "InServer",
		IsStudio = false,
		PortAvailable = true,
		Catalog = {
			IsPlaylistAvailable = function(_playlist: any): (boolean, string?)
				return true, nil
			end,
		},
	}
	for key, value in changes or {} do
		base[key] = value
	end
	return base
end

return function(t: TestKit.Context)
	t.describe("ranked while its results can't be saved", function()
		t.it("the switch stays off: ranked records live in one server's memory", function()
			t.expect(RankedConfig.Storage.UseDataStores).toBe(false)
		end)

		t.it("a live server never offers a ranked queue; with storage on it would (while ranked is on)", function()
			local ranked = 0
			for _, playlist in QueueConfig.Playlists do
				if playlist.Ranked == true and playlist.StudioOnly ~= true then
					ranked += 1
					-- (audit 2026-11-13, round 4: Remove Ranked) RankedEnabled = true: the storage rule alone (Audit/Server/RemoveRanked pins the rest)
					local ok, reason = QueueRules.availability(playlist, context({ RankedEnabled = true }))
					t.expect(ok).toBe(false)
					t.expect(reason).toBe("PlaylistUnavailable")
					t.expect((QueueRules.availability(playlist, context({ RankedSaves = true, RankedEnabled = true })))).toBe(true)
				end
			end
			t.expect(ranked >= 1).toBe(true)
		end)

		t.it("Studio keeps ranked on its sandbox store (while ranked is on); other playlists are untouched", function()
			t.expect((QueueRules.availability(QueueConfig.Playlists.RankedTurfWar, context({ IsStudio = true, RankedEnabled = true })))).toBe(true)
			t.expect((QueueRules.availability(QueueConfig.Playlists.DevRanked, context({ IsStudio = true, RankedEnabled = true })))).toBe(true)
			t.expect((QueueRules.availability(QueueConfig.Playlists.Duels1v1, context()))).toBe(true)
			t.expect((QueueRules.availability(QueueConfig.Playlists.QuickTurfWar, context()))).toBe(true)
		end)
	end)
end
