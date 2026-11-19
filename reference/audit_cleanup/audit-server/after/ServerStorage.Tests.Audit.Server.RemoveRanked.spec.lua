--!strict
-- Audit/Server (2026-11-13, round 4: Remove Ranked; the user: "Remove Ranked"): with RankedConfig.Enabled = false ranked is
-- removed for players, reversibly. QueueConfig's ranked playlists are not queueable (they follow the switch at require
-- time), QueueRules offers no ranked playlist anywhere (Studio included), QueueCore refuses a ranked search, matchmaking
-- never forms one (so OpenMatches, which only serves what MatchFormer.Forms offers, never lists one), and the playlist
-- lists the menus build from the shared config hold no ranked entry. RankedService stays in the place, dormant: its Init
-- opens no store and hooks nothing, so it sends no RankedStatus / RankedLeaderboard (checked live in the lead's pass).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)
local Services = ServerScriptService.Server.Services
local LocalQueuePool = require(Services.QueueService.LocalQueuePool)
local MatchFormer = require(Services.MatchmakingService.MatchFormer)
local QueueCore = require(Services.QueueService.QueueCore)
local QueueRules = require(Services.MatchmakingService.QueueRules)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local SocialFakes = require(script.Parent.Parent.Parent.Social.Fakes.SocialFakes)
local PlaylistModel = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Model.PlaylistModel)

local function rankedIds(): { string }
	local ids: { string } = {}
	for id, playlist in QueueConfig.Playlists do
		if playlist.Ranked == true then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	return ids
end

-- A Studio lobby with no rotation and a catalog that offers everything: only the ranked rules can refuse.
local function context(changes: { [string]: any }?): QueueRules.Context
	local base: any = {
		IsMatchServer = false,
		RotationRuns = false,
		LauncherKind = "InServer",
		IsStudio = true,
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

-- The real QueueCore over the real playlists (solo players, a local pool).
local function queueCore(): (QueueCore.QueueCore, SocialFakes.PlayerDirectory)
	local players = SocialFakes.players()
	players.Add(1)
	local clock = SocialFakes.clock()
	local statuses = SocialFakes.recorder()
	local core = QueueCore.new({
		Now = clock.Now,
		FindPlayer = players.Find,
		Publish = statuses.Publish,
		Parties = {
			GetPartyIdOf = function(_userId: number): string?
				return nil
			end,
			GetLeaderUserId = function(_partyId: string): number?
				return nil
			end,
			GetMemberUserIds = function(_partyId: string): { number }?
				return nil
			end,
			AreAllReady = function(_partyId: string): boolean
				return true
			end,
		},
		Pool = LocalQueuePool.new(),
		Settings = { MaxSearchTime = 100, StatusRefreshInterval = 5, EntryTtl = 1200 } :: any,
		RequireReadyToQueue = true,
		FoundHold = 3,
		Report = statuses.Report,
		Changed = function(_queueId: string) end,
		Log = SocialFakes.silentLog(),
	})
	return core, players
end

return function(t: TestKit.Context)
	t.describe("Remove Ranked (RankedConfig.Enabled)", function()
		t.it("the switch is off", function()
			t.expect(RankedConfig.Enabled).toBe(false)
		end)

		t.it("every ranked playlist follows it (not queueable); the other playlists are untouched", function()
			t.expect(rankedIds()).toEqual({ "DevRanked", "RankedTeamDeathmatch", "RankedTurfWar" })
			for _, id in rankedIds() do
				t.expect(QueueConfig.Playlists[id].Queueable).toBe(false)
			end
			for _, id in { "QuickTurfWar", "QuickTeamDeathmatch", "QuickCaptureTheFlag", "QuickFreeForAll", "Duels1v1", "Duels4v4", "DevTurfWar", "DevSolo" } do
				t.expect(QueueConfig.Playlists[id].Queueable).toBe(true)
			end
			t.expect(QueueConfig.Playlists.Custom.Queueable).toBe(false)
		end)

		t.it("a ranked search is refused, Studio's DevRanked included; a quick-play search still starts", function()
			local core, players = queueCore()
			local player = players.Find(1) :: Player
			for _, id in rankedIds() do
				local ok, reason = core:Join(player, id)
				t.expect(ok).toBe(false)
				t.expect(reason).toBe("NotQueueable")
			end
			t.expect((core:Join(player, "QuickTurfWar"))).toBe(true)
		end)

		t.it("QueueRules offers no ranked playlist anywhere while ranked is removed; RankedEnabled = true gives the old answers", function()
			for _, id in rankedIds() do
				local playlist = QueueConfig.Playlists[id]
				local ok, reason = QueueRules.availability(playlist, context())
				t.expect(ok).toBe(false)
				t.expect(reason).toBe("PlaylistUnavailable")
				-- ranked on: Studio offers it on the sandbox store; a live server still refuses it (storage off / Studio-only)
				t.expect((QueueRules.availability(playlist, context({ RankedEnabled = true })))).toBe(true)
				ok, reason = QueueRules.availability(playlist, context({ RankedEnabled = true, IsStudio = false }))
				t.expect(ok).toBe(false)
				t.expect(reason).toBe("PlaylistUnavailable")
			end
			t.expect((QueueRules.availability(QueueConfig.Playlists.QuickTurfWar, context()))).toBe(true)
			t.expect((QueueRules.availability(QueueConfig.Playlists.DevTurfWar, context()))).toBe(true)
		end)

		t.it("matchmaking never forms a ranked match, so OpenMatches never lists one", function()
			for _, id in rankedIds() do
				t.expect(MatchFormer.Forms(QueueConfig.Playlists[id], true)).toBe(false)
				t.expect(MatchFormer.Forms(QueueConfig.Playlists[id], false)).toBe(false)
			end
		end)

		t.it("the playlist lists built from the shared config hold no ranked entry, in Studio or live", function()
			for _, studio in { false, true } do
				local listed = 0
				for _, view in PlaylistModel.list(studio, nil) do
					listed += 1
					t.expect(QueueConfig.Playlists[view.Id].Ranked).never.toBe(true)
				end
				t.expect(listed > 0).toBe(true)
				for _, id in rankedIds() do
					t.expect(PlaylistModel.get(id, studio)).toBeNil()
				end
			end
		end)
	end)
end
