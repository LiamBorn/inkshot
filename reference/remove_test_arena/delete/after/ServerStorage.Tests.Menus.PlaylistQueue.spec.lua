--!strict
-- PLAY screen playlists (Menus/Model/PlaylistModel) and the matchmaking status panel model
-- (Menus/Model/QueueModel): listing rules, learnt availability, request / status / found / refuse
-- transitions and the elapsed clock.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local Model = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Model
local PlaylistModel = require(Model.PlaylistModel)
local QueueModel = require(Model.QueueModel)

local function ids(list: { PlaylistModel.PlaylistView }): { string }
	local result = {}
	for _, view in list do
		table.insert(result, view.Id)
	end
	return result
end

return function(t: TestKit.Context)
	t.describe("PlaylistModel", function()
		t.it("lists queueable playlists in menu order, Turf War first and featured", function()
			local list = PlaylistModel.list(false, nil)
			t.expect(list[1].Id).toBe("QuickTurfWar")
			t.expect(list[1].Featured).toBe(true)
			t.expect(list[1].PlayersLabel).toBe("4v4")
			t.expect(list[1].ModeName).toBe("Turf War")
			for index = 2, #list do
				t.expect(list[index].Order >= list[index - 1].Order).toBe(true)
				t.expect(list[index].Featured).toBe(false)
			end
			t.expect(table.find(ids(list), "Custom")).toBeNil() -- private rooms use codes, not the queue
		end)

		t.it("shows Studio-only playlists only in Studio, after the public ones", function()
			local public = ids(PlaylistModel.list(false, nil))
			t.expect(table.find(public, "DevTurfWar")).toBeNil()
			t.expect(table.find(public, "DevDummy")).toBeNil()
			local studio = PlaylistModel.list(true, nil)
			local studioIds = ids(studio)
			local devIndex = table.find(studioIds, "DevTurfWar")
			t.expect(devIndex).never.toBeNil()
			t.expect(studio[devIndex :: number].Dev).toBe(true)
			t.expect(studio[devIndex :: number].ModeId).toBe("TurfWar")
			t.expect((devIndex :: number) > #public).toBe(true)
			t.expect(PlaylistModel.get("DevTurfWar", false)).toBeNil()
			t.expect(PlaylistModel.get("DevTurfWar", true)).never.toBeNil()
		end)

		t.it("DevTurfWar is a bot-filled Studio-only Turf War that starts at once", function()
			local playlist = QueueConfig.Playlists.DevTurfWar
			t.expect(playlist.StudioOnly).toBe(true)
			t.expect(playlist.Queueable).toBe(true)
			t.expect(playlist.ModeId).toBe("TurfWar")
			t.expect(playlist.BotFill).toBe(true)
			t.expect(playlist.SearchExpansion[1].After).toBe(0)
			t.expect(playlist.SearchExpansion[1].MinHumansFraction).toBe(0)
		end)

		t.it("carries learnt availability and labels free-for-all sizes", function()
			local known: { [string]: PlaylistModel.Availability } =
				{ QuickTeamDeathmatch = "Unavailable", QuickTurfWar = "Available" }
			local list = PlaylistModel.list(false, known)
			local byId: { [string]: PlaylistModel.PlaylistView } = {}
			for _, view in list do
				byId[view.Id] = view
			end
			t.expect(byId.QuickTurfWar.Availability).toBe("Available")
			t.expect(byId.QuickTeamDeathmatch.Availability).toBe("Unavailable")
			t.expect(byId.QuickCaptureTheFlag.Availability).toBe("Unknown")
			t.expect(byId.QuickFreeForAll.PlayersLabel).toBe("8 PLAYERS")
			t.expect(byId.Duels1v1.PlayersLabel).toBe("1v1")
		end)

		t.it("maps refusal reasons to text and availability", function()
			t.expect(PlaylistModel.isUnavailableReason("ModeUnavailable")).toBe(true)
			t.expect(PlaylistModel.isUnavailableReason("NoMapForMode")).toBe(true)
			t.expect(PlaylistModel.isUnavailableReason("PartyNotReady")).toBe(false)
			t.expect(PlaylistModel.isUnavailableReason(nil)).toBe(false)
			t.expect(PlaylistModel.reasonText("InMatch")).toBe("Finish your match first")
			t.expect(PlaylistModel.reasonText(nil)).toBe("Couldn't start the search")
			t.expect(PlaylistModel.reasonText("SomethingNew")).toBe("Couldn't start the search")
		end)
	end)

	t.describe("QueueModel", function()
		t.it("goes Requesting -> Searching -> Found and reports each step once", function()
			local queue = QueueModel.new()
			t.expect(QueueModel.view(queue, 0).Active).toBe(false)
			QueueModel.onRequest(queue, "QuickTurfWar", 1)
			local requesting = QueueModel.view(queue, 1)
			t.expect(requesting.Active).toBe(true)
			t.expect(requesting.CanCancel).toBe(true)
			local started = QueueModel.onStatus(queue, { QueueId = "QuickTurfWar", State = "Searching", SearchStartedAt = 100, EstimatedWait = 30 }, 1.2)
			t.expect(started).toEqual({ Kind = "Started", QueueId = "QuickTurfWar" })
			t.expect(QueueModel.onStatus(queue, { QueueId = "QuickTurfWar", State = "Searching", SearchStartedAt = 100, EstimatedWait = 20 }, 6)).toBeNil()
			local view = QueueModel.view(queue, 172.5)
			t.expect(view.ElapsedText).toBe("1:12")
			t.expect(view.WaitText).toBe("about 0:20")
			local found = QueueModel.onStatus(queue, { QueueId = "QuickTurfWar", State = "Found" }, 7)
			t.expect(found).toEqual({ Kind = "Found", QueueId = "QuickTurfWar" })
			t.expect(QueueModel.view(queue, 180).CanCancel).toBe(false)
			QueueModel.onStatus(queue, { State = "Idle" }, 10)
			t.expect(QueueModel.view(queue, 180).Active).toBe(false)
		end)

		t.it("reports a refused join, with or without a reason", function()
			local queue = QueueModel.new()
			QueueModel.onRequest(queue, "QuickTeamDeathmatch", 1)
			local refused = QueueModel.onStatus(queue, { State = "Idle", Reason = "ModeUnavailable" }, 1.1) :: any
			t.expect(refused.Kind).toBe("Refused")
			t.expect(refused.QueueId).toBe("QuickTeamDeathmatch")
			t.expect(refused.Reason).toBe("ModeUnavailable")
			QueueModel.onRequest(queue, "QuickGunGame", 2)
			local silent = QueueModel.onStatus(queue, { State = "Idle" }, 2.1) :: any
			t.expect(silent.Kind).toBe("Refused")
			t.expect(silent.Reason).toBeNil()
		end)

		t.it("drops unanswered requests after the timeout", function()
			local queue = QueueModel.new()
			QueueModel.onRequest(queue, "QuickTurfWar", 10)
			t.expect(QueueModel.step(queue, 10 + QueueModel.RequestTimeout - 0.1)).toBeNil()
			local outcome = QueueModel.step(queue, 10 + QueueModel.RequestTimeout) :: any
			t.expect(outcome.Reason).toBe("NoResponse")
			t.expect(queue.Phase).toBe("Idle")
		end)

		t.it("cancelling ends quietly; a server-ended search reports its reason", function()
			local queue = QueueModel.new()
			QueueModel.onRequest(queue, "QuickTurfWar", 1)
			QueueModel.onStatus(queue, { QueueId = "QuickTurfWar", State = "Searching", SearchStartedAt = 1 }, 1)
			QueueModel.onCancel(queue, 2)
			t.expect(QueueModel.view(queue, 2).Phase).toBe("Cancelling")
			t.expect(QueueModel.onStatus(queue, { State = "Idle" }, 2.2)).toBeNil()
			QueueModel.onRequest(queue, "QuickTurfWar", 3)
			QueueModel.onStatus(queue, { QueueId = "QuickTurfWar", State = "Searching", SearchStartedAt = 3 }, 3)
			local ended = QueueModel.onStatus(queue, { State = "Idle", Reason = "SearchTimeout" }, 900) :: any
			t.expect(ended.Kind).toBe("Ended")
			t.expect(ended.Reason).toBe("SearchTimeout")
		end)

		t.it("MatchFound moves a search to Found and reset clears the panel", function()
			local queue = QueueModel.new()
			QueueModel.onRequest(queue, "DevTurfWar", 1)
			QueueModel.onStatus(queue, { QueueId = "DevTurfWar", State = "Searching", SearchStartedAt = 1 }, 1)
			QueueModel.onMatchFound(queue, { MatchId = "m1", ModeId = "TurfWar", MapId = "SpecArena", Teleporting = false })
			t.expect(queue.Phase).toBe("Found")
			t.expect((queue.Found :: any).MapId).toBe("SpecArena")
			QueueModel.reset(queue)
			t.expect(QueueModel.view(queue, 5).Active).toBe(false)
		end)

		t.it("formats the clock", function()
			t.expect(QueueModel.clock(0)).toBe("0:00")
			t.expect(QueueModel.clock(59.9)).toBe("0:59")
			t.expect(QueueModel.clock(61)).toBe("1:01")
			t.expect(QueueModel.clock(-4)).toBe("0:00")
		end)
	end)
end
