--!strict
-- QueueRules (matchmaking 2026-10-20, BACKEND C1 / C2 / F8; reference/matchmaking/build/CONTRACT.md): which playlists a
-- server offers and who may search. A phase 2 lobby queues while its rotation runs (ranked excepted: RankedService
-- forms in this server); phase 1 refuses everything while it runs; a match server offers nothing; a player deployed in
-- the lobby's round is refused "InRound".

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local QueueRules = require(ServerScriptService.Server.Services.MatchmakingService.QueueRules)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local PLAYLISTS = QueueConfig.Playlists

local function catalog(answer: string?): QueueRules.Catalog
	return {
		IsPlaylistAvailable = function(_playlist: any): (boolean, string?)
			if answer ~= nil then
				return false, answer
			end
			return true, nil
		end,
	}
end

local function context(changes: { [string]: any }?): QueueRules.Context
	local base: any = {
		IsMatchServer = false,
		RotationRuns = true,
		LauncherKind = "ReservedServer",
		IsStudio = false,
		PortAvailable = true,
		Catalog = catalog(nil),
	}
	for key, value in changes or {} do
		base[key] = value
	end
	return base
end

local function member(changes: { [string]: any }?): QueueRules.Member
	local base: any = { InCustomLobby = false, InMatch = false, Deployed = false, RotationRuns = true }
	for key, value in changes or {} do
		base[key] = value
	end
	return base
end

return function(t: TestKit.Context)
	t.describe("availability", function()
		t.it("a phase 2 lobby offers the Duels and the arcade while its rotation runs", function()
			for _, id in { "Duels1v1", "Duels2v2", "Duels3v3", "Duels4v4", "QuickCaptureTheFlag", "QuickTeamDeathmatch", "QuickFreeForAll" } do
				local ok, reason = QueueRules.availability(PLAYLISTS[id], context())
				t.expect(ok).toBe(true)
				t.expect(reason).toBeNil()
			end
		end)

		t.it("ranked stays refused on a phase 2 lobby (F8), with or without the rotation", function()
			local ok, reason = QueueRules.availability(PLAYLISTS.RankedTurfWar, context())
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("RotationRunning")
			ok, reason = QueueRules.availability(PLAYLISTS.RankedTeamDeathmatch, context({ RotationRuns = false }))
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("PlaylistUnavailable")
			ok, reason = QueueRules.availability(PLAYLISTS.DevRanked, context({ IsStudio = true }))
			t.expect(reason).toBe("RotationRunning")
		end)

		t.it("phase 1 refuses every search while the rotation runs (Chat 44), and runs as before without it", function()
			local phase1 = context({ LauncherKind = "InServer" })
			for _, id in { "Duels1v1", "QuickTurfWar", "RankedTurfWar" } do
				local ok, reason = QueueRules.availability(PLAYLISTS[id], phase1)
				t.expect(ok).toBe(false)
				t.expect(reason).toBe("RotationRunning")
			end
			t.expect((QueueRules.availability(PLAYLISTS.Duels1v1, context({ LauncherKind = "InServer", RotationRuns = false })))).toBe(true)
			local _, why = QueueRules.availability(PLAYLISTS.Duels1v1, context({ LauncherKind = "InServer", RotationRuns = false, PortAvailable = false }))
			t.expect(why).toBe("MatchmakingUnavailable")
		end)

		t.it("a match server offers nothing", function()
			for _, id in { "Duels1v1", "QuickFreeForAll", "DevSolo" } do
				local ok, reason = QueueRules.availability(PLAYLISTS[id], context({ IsMatchServer = true, IsStudio = true, RotationRuns = false }))
				t.expect(ok).toBe(false)
				t.expect(reason).toBe("MatchServer")
			end
		end)

		t.it("Studio-only playlists only in Studio, then the catalog decides", function()
			local _, reason = QueueRules.availability(PLAYLISTS.DevSolo, context())
			t.expect(reason).toBe("PlaylistUnavailable")
			t.expect((QueueRules.availability(PLAYLISTS.DevSolo, context({ IsStudio = true })))).toBe(true)
			_, reason = QueueRules.availability(PLAYLISTS.Duels4v4, context({ Catalog = catalog("NoMapForMode") }))
			t.expect(reason).toBe("NoMapForMode")
		end)
	end)

	t.describe("eligibility", function()
		t.it("refuses a player deployed in the running round (InRound), not one in the lobby", function()
			local ok, reason = QueueRules.eligibility(member({ Deployed = true }))
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("InRound")
			t.expect((QueueRules.eligibility(member()))).toBe(true)
			-- the rotation off (the classic flow marks everyone Deployed): queueing is not blocked by it
			t.expect((QueueRules.eligibility(member({ Deployed = true, RotationRuns = false })))).toBe(true)
		end)

		t.it("keeps the custom lobby and phase 1 match checks first", function()
			local _, reason = QueueRules.eligibility(member({ InCustomLobby = true, Deployed = true }))
			t.expect(reason).toBe("InCustomLobby")
			_, reason = QueueRules.eligibility(member({ InMatch = true, Deployed = true }))
			t.expect(reason).toBe("InMatch")
		end)
	end)
end
