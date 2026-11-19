--!strict
-- (Chat 27B) RANKED on the PLAY screen: RankedModel (open / locked with the lockout countdown or the
-- block reason) and the Play screen mounting Chat 22's RankedPanel (RankedController:CreatePanel) in a
-- menu panel, restyled, with its own small queue buttons hidden: the ranked PLAY cards (menu style,
-- pad focus, touch size) are locked with the reason, and picking one while locked never queues.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig) -- (2026-11-13) Enabled: "Remove Ranked"
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Menus = Controllers.UIController.Menus
local MenuTheme = require(Menus.MenuTheme)
local Kit = require(Menus.Kit)
local QueueModel = require(Menus.Model.QueueModel)
local RankedModel = require(Menus.Model.RankedModel)
local RankedPanel = require(Controllers.RankedController.RankedPanel)

local function status(overrides: { [string]: any }?): any
	local value: { [string]: any } = {
		Loaded = true,
		SeasonId = 1,
		SeasonName = "Season 1",
		SeasonState = "Active",
		SeasonEndsIn = 86400,
		Rank = { Tier = 0, Division = 0, Points = 0 },
		Placed = false,
		Protection = 0,
		PlacementPlayed = 2,
		PlacementRequired = 5,
		SeasonMatches = 2,
		SeasonWins = 1,
		SeasonLosses = 1,
		SeasonDraws = 0,
		PenaltySeconds = 0,
		CanQueue = true,
		InRankedMatch = false,
		Sandbox = true,
	}
	local extra: { [string]: any } = overrides or {}
	for key, item in extra do
		value[key] = item
	end
	return value
end

-- A RankedController stand-in (the methods RankedPanel and RankedModel use).
local function fakeRanked(current: any?, penalty: number?): any
	local ranked: any = {
		Status = current,
		Penalty = penalty or 0,
		Joined = {},
		StatusChanged = Signal.new(),
		ResultReceived = Signal.new(),
		LeaderboardChanged = Signal.new(),
	}
	function ranked.GetStatus(self: any)
		return self.Status
	end
	function ranked.GetLastResult(_self: any)
		return nil
	end
	function ranked.GetLeaderboard(_self: any)
		return nil
	end
	function ranked.GetPenaltyRemaining(self: any): number
		return self.Penalty
	end
	function ranked.GetPlaylists(_self: any): { any }
		local list = {}
		for _, playlist in QueueConfig.Playlists do
			if (playlist :: any).Ranked == true and playlist.Queueable then
				table.insert(list, playlist)
			end
		end
		table.sort(list, function(a, b)
			return a.Order < b.Order
		end)
		return list
	end
	function ranked.JoinQueue(self: any, queueId: string)
		table.insert(self.Joined, queueId)
		return true, nil
	end
	function ranked.DescribeReason(_self: any, reason: string?): string
		return if reason == "SecurityLevel" then "Ranked is unavailable while your account is under review" else tostring(reason)
	end
	function ranked.CreatePanel(self: any, options: any)
		return RankedPanel.new(self, options)
	end
	return ranked
end

local function fakeApp(ranked: any): any
	local app: any = {
		Profile = nil,
		Queue = QueueModel.new(),
		Availability = {},
		Studio = true,
		QueueChanged = Signal.new(),
		DeviceChanged = Signal.new(),
		Joined = {},
		Toasts = {},
	}
	app.GetDevice = function()
		return "KeyboardMouse"
	end
	app.GetPadStyle = function()
		return "Xbox"
	end
	app.Cue = function() end
	app.Back = function() end
	app.Open = function() end
	app.LeaveQueue = function() end
	app.JoinQueue = function(queueId: string)
		table.insert(app.Joined, queueId)
	end
	app.Toast = function(text: string)
		table.insert(app.Toasts, text)
	end
	app.GetRanked = function()
		return ranked
	end
	return app
end

local function find(root: Instance, name: string): Instance?
	for _, object in root:GetDescendants() do
		if object.Name == name then
			return object
		end
	end
	return nil
end

local function rankedPlaylistId(): string
	local ids, anyIds = {}, {}
	for id, playlist in QueueConfig.Playlists do
		if (playlist :: any).Ranked == true then
			table.insert(anyIds, id) -- (2026-11-13) a ranked playlist even when "Remove Ranked" made it unqueueable
			if playlist.Queueable and not playlist.StudioOnly then
				table.insert(ids, id)
			end
		end
	end
	table.sort(ids)
	table.sort(anyIds)
	return ids[1] or anyIds[1]
end

return function(t: TestKit.Context)
	t.describe("RankedModel", function()
		t.it("is open, loading, locked with a countdown, or blocked with the reason", function()
			t.expect(RankedModel.gate(nil).Badge).toBe("SOON")
			t.expect(RankedModel.gate(fakeRanked(nil)).Badge).toBe("WAIT")
			local open = RankedModel.gate(fakeRanked(status()))
			t.expect(open.CanQueue).toBe(true)
			t.expect(open.Badge).toBe("RANKED")
			local locked = RankedModel.gate(fakeRanked(status({ CanQueue = false, BlockReason = "RankedPenalty" }), 299.2))
			t.expect(locked.CanQueue).toBe(false)
			t.expect(locked.LockoutSeconds).toBeCloseTo(299.2, 1e-6)
			t.expect(locked.Text).toBe("Locked for 5:00 — you left a ranked match")
			local blocked = RankedModel.gate(fakeRanked(status({ CanQueue = false, BlockReason = "SecurityLevel" })))
			t.expect(blocked.Text).toBe("Ranked is unavailable while your account is under review")
			t.expect(blocked.Badge).toBe("LOCKED")
			t.expect(RankedModel.clock(3725)).toBe("1:02:05")
			t.expect(RankedModel.isRanked(rankedPlaylistId())).toBe(true)
			t.expect(RankedModel.isRanked("QuickTurfWar")).toBe(false)
		end)
	end)

	t.describe("PLAY screen RANKED column", function()
		t.it("mounts RankedController's panel in a menu panel and locks the ranked cards with the reason", function()
			local Play = require(Menus.Screens.Play)
			local ranked = fakeRanked(status({ CanQueue = false, BlockReason = "RankedPenalty" }), 120)
			local app = fakeApp(ranked)
			local canvas = Instance.new("Frame")
			local screen = Play.new(app, canvas)
			screen:Layout(Vector2.new(1920, 1080), false)
			screen:Show()
			-- (2026-11-13, the user: "Remove Ranked") RankedConfig.Enabled = false: no RANKED column and no ranked card
			if (RankedConfig :: any).Enabled == false then
				t.expect(find(screen.Root, "RankedColumn")).toBeNil()
				t.expect(find(screen.Root, rankedPlaylistId())).toBeNil()
				screen:Destroy()
				canvas:Destroy()
				return
			end
			local column = find(screen.Root, "RankedColumn")
			t.expect(column).never.toBeNil()
			local panel = Play.GetRankedPanel(screen)
			t.expect(panel).never.toBeNil()
			local frame = panel.Frame :: Frame
			t.expect(frame.Parent).toBe(column)
			t.expect(frame.BackgroundTransparency).toBe(1)
			local title = frame:FindFirstChild("Title") :: TextLabel
			t.expect(title.FontFace).toBe(MenuTheme.Font.Display)
			local queue = frame:FindFirstChild("Queue") :: Frame
			t.expect(queue.Visible).toBe(false) -- the ranked PLAY cards are the entry points
			local notice = frame:FindFirstChild("Notice") :: TextLabel
			t.expect((string.find(notice.Text, "Ranked locked for", 1, true))).never.toBeNil()

			local id = rankedPlaylistId()
			local card = find(screen.Root, id) :: GuiButton
			t.expect(card).never.toBeNil()
			local state = card:FindFirstChild("State", true) :: TextLabel
			t.expect((string.find(state.Text, "LOCKED FOR", 1, true))).never.toBeNil()
			Kit.activate(card)
			t.expect(#app.Joined).toBe(0)
			t.expect(app.Toasts[#app.Toasts]).toBe("Locked for 2:00 — you left a ranked match")

			-- The lockout ends: the card opens and queues.
			ranked.Penalty = 0
			ranked.Status = status()
			ranked.StatusChanged:Fire()
			task.wait()
			t.expect(state.Text).toBe("")
			Kit.activate(card)
			t.expect(app.Joined).toEqual({ id })

			screen:Destroy()
			t.expect(frame.Parent).toBeNil() -- the panel is destroyed with the screen
			canvas:Destroy()
		end)

		t.it("shows no column without ranked playlists or a RankedController", function()
			local Play = require(Menus.Screens.Play)
			local app = fakeApp(nil)
			local canvas = Instance.new("Frame")
			local screen = Play.new(app, canvas)
			screen:Layout(Vector2.new(1920, 1080), false)
			t.expect(find(screen.Root, "RankedColumn")).toBeNil()
			t.expect(Play.GetRankedPanel(screen)).toBeNil()
			screen:Destroy()
			canvas:Destroy()
		end)
	end)
end
