--!strict
--[[
	Lobby/Matchmaking (2026-10-20, matchmaking build, banner session; reference/matchmaking/PLAN.md §2 / §4,
	notes/mm-lobby.md B1-B12, build/CONTRACT.md; record build/banner/CHANGES.md): the matchmaking banner.
	  * MatchmakingModel (pure): states, mode labels, the clock, ADDING BOTS..., reasons, switches, cancels, the found /
	    teleport / failed sequence, Solo, request timeouts.
	  * The template StarterGui.UI.MatchmakingScreen (Figma 1160:242): settings, parts, anchors, no Active cover.
	  * The Banner binder on a detached clone, moved only by Step: the land (B1), dots / clock (B2), the ✖ hover (B3) and
	    press (B4), MATCH FOUND! (B7), the flip (B10), the dock (B11), the layout (B12, pure).
	  * MatchmakingController with a fake clock / network / teleport screen / wipe: Join / Leave and the remotes, the
	    land after a menu's Back, the whole teleport hand-off, a failed teleport, the Studio trip, the rollback switch,
	    the match-server gate, StateChanged.
	  * The lobby wiring this build added (LobbyController role gate / SpawnAction / Spawn Direct, the old menus
	    silenced), read from the sources.
	Detached, non-Archivable clones in ServerStorage; nothing is drawn and nothing stays.
	(2026-11-02, LobbyHUDNewPolished build, lhp-matchbar) Once the Matching Bar (Lobby/MatchingBar.spec) is the live
	MatchmakingScreen, this banner is parked as Drafts.MatchmakingScreen_Banner and still tested here: it is the rollback.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Controller = require(Controllers.MatchmakingController) :: any
local Model = require(Controllers.MatchmakingController.MatchmakingModel) :: any
local Banner = require(Controllers.MatchmakingController.Banner) :: any
local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig) :: any

local FOLDER = "MatchmakingSpec"
local SCALER_BYTES, SCALER_SUM = 4123, 4277262801
local GREY = Color3.fromRGB(140, 143, 156)
local LIME = Color3.fromRGB(178, 240, 44)
local RED = Color3.fromRGB(255, 80, 64)

local function template(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("MatchmakingScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "MatchmakingBanner" then
		return live
	end
	-- (2026-11-02, lhp-matchbar) parked after the Matching Bar swap (the rollback)
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local parked = if drafts ~= nil then drafts:FindFirstChild("MatchmakingScreen_Banner") else nil
	if parked ~= nil and parked:IsA("ScreenGui") and parked:GetAttribute("Version") == "MatchmakingBanner" then
		return parked
	end
	return nil
end

local function find(root: Instance, path: string): any
	local node: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		node = if node ~= nil then node:FindFirstChild(part) else nil
	end
	return node
end

local function sum(text: string): number
	local h = 0
	for i = 1, #text do
		h = (h * 31 + string.byte(text, i)) % 4294967296
	end
	return h
end

local function same(a: Color3, b: Color3): boolean
	return math.abs(a.R - b.R) < 0.01 and math.abs(a.G - b.G) < 0.01 and math.abs(a.B - b.B) < 0.01
end

local function clone(): (ScreenGui, Folder)
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder.Archivable = false
	folder.Parent = ServerStorage
	local gui = (template() :: ScreenGui):Clone()
	gui.Archivable = false
	gui.Parent = folder
	return gui, folder
end

-- a config with the Duels on "BotsAfter" (plan D4) and a Solo playlist, for the pure cases
local function botsAfterConfig(): any
	return {
		Matchmaking = { CompetitiveFill = "BotsAfter" },
		Playlists = {
			Duels2v2 = { Id = "Duels2v2", Kind = "Duels", ModeId = "Duel", Queueable = true, TeamCount = 2, TeamSize = 2, SearchExpansion = { { After = 0, MinHumansFraction = 1 }, { After = 20, MinHumansFraction = 0 } } },
			QuickTeamDeathmatch = { Id = "QuickTeamDeathmatch", Kind = "QuickPlay", ModeId = "TeamDeathmatch", Queueable = true, TeamCount = 2, TeamSize = 4, SearchExpansion = { { After = 0, MinHumansFraction = 1 }, { After = 30, MinHumansFraction = 0 } } },
			Solo1 = { Id = "Solo1", Kind = "Duels", ModeId = "Duel", Queueable = true, TeamCount = 2, TeamSize = 1, Solo = true, SearchExpansion = {} },
		},
	}
end

------------------------------------------------------------------------------------------------
-- the controller rig: a fake environment on a clone of the template
------------------------------------------------------------------------------------------------

type Rig = {
	Gui: ScreenGui,
	Folder: Folder,
	Fired: { string },
	Calls: { string },
	States: { string },
	State: { Clock: number, Server: number, Role: string, Menus: boolean, Teleport: boolean, Covered: (() -> ())?, Invite: GuiObject?, PhaseInfo: any },
	Connection: any,
}

local function rig(): Rig
	local gui, folder = clone()
	local fired: { string } = {}
	local calls: { string } = {}
	local states: { string } = {}
	local state = { Clock = 100, Server = 5000, Role = "Lobby", Menus = false, Teleport = true, Covered = nil :: (() -> ())?, Invite = nil :: GuiObject?, PhaseInfo = nil :: any }
	local teleport = {
		Prepare = function(hint: any)
			table.insert(calls, string.format("Prepare %s %s %s %s", tostring(hint.MatchId), tostring(hint.QueueId), tostring(hint.MapId), tostring(hint.TeamSize)))
			return nil
		end,
		Show = function(hint: any)
			table.insert(calls, "TeleportShow " .. tostring(hint.QueueId))
		end,
		SetPhase = function(phase: string, info: any)
			table.insert(calls, "Phase " .. phase)
			state.PhaseInfo = info
		end,
		Hide = function()
			table.insert(calls, "TeleportHide")
		end,
	}
	Controller:Stop()
	Controller:UseEnv({
		Clock = function(): number
			return state.Clock
		end,
		ServerNow = function(): number
			return state.Server
		end,
		Fire = function(name: string, payload: any)
			table.insert(fired, name .. " " .. tostring(payload.QueueId))
		end,
		Studio = function(): boolean
			return true
		end,
		Role = function(): string
			return state.Role
		end,
		Show = function(): boolean
			table.insert(calls, "Show")
			return true
		end,
		Hide = function(): boolean
			table.insert(calls, "Hide")
			return true
		end,
		Menus = function(): boolean
			return state.Menus
		end,
		Teleport = function(): any
			return if state.Teleport then teleport else nil
		end,
		Wipe = function(onCovered: () -> ()): any
			table.insert(calls, "Wipe")
			state.Covered = onCovered
			return {
				Release = function()
					table.insert(calls, "Release")
				end,
			}
		end,
		Sound = function(_cue: string) end,
		Invite = function(): GuiObject?
			return state.Invite
		end,
	})
	local connection = Controller.StateChanged:Connect(function(s: any)
		table.insert(states, s.State)
	end)
	Controller:Bind(gui)
	return { Gui = gui, Folder = folder, Fired = fired, Calls = calls, States = states, State = state, Connection = connection }
end

local function done(r: Rig)
	r.Connection:Disconnect()
	Controller:Stop()
	r.Folder:Destroy()
end

-- the spec clock: env.Clock, the server time and the frame step move together
local function run(r: Rig, seconds: number)
	for _ = 1, math.max(1, math.floor(seconds * 60 + 0.5)) do
		r.State.Clock += 1 / 60
		r.State.Server += 1 / 60
		Controller:Step(1 / 60)
	end
end

local function banner(): any
	return Controller:Inspect().Banner or {}
end

local function has(list: { string }, value: string): boolean
	return table.find(list, value) ~= nil
end

local function indexOf(list: { string }, value: string): number
	return table.find(list, value) or 0
end

local function stepBinder(b: any, seconds: number)
	for _ = 1, math.max(1, math.floor(seconds * 60 + 0.5)) do
		b:Step(1 / 60)
	end
end

return function(t: TestKit.Context)
	t.afterEach(function()
		Controller:Stop()
		local left = ServerStorage:FindFirstChild(FOLDER)
		while left ~= nil do
			left:Destroy()
			left = ServerStorage:FindFirstChild(FOLDER)
		end
	end)

	----------------------------------------------------------------------------------------------
	t.describe("MatchmakingModel", function()
		t.it("formats the clock and names the modes from the playlists (1V1-4V4, TDM / CTF / FFA, SOLO)", function()
			t.expect(Model.clock(0)).toBe("0:00")
			t.expect(Model.clock(46.9)).toBe("0:46")
			t.expect(Model.clock(600)).toBe("10:00")
			t.expect(Model.modeLabel("Duels1v1")).toBe("1V1")
			t.expect(Model.modeLabel("Duels2v2")).toBe("2V2")
			if QueueConfig.Playlists.Duels4v4 ~= nil then
				t.expect(Model.modeLabel("Duels3v3")).toBe("3V3")
				t.expect(Model.modeLabel("Duels4v4")).toBe("4V4")
			end
			t.expect(Model.modeLabel("QuickTeamDeathmatch")).toBe("TDM")
			t.expect(Model.modeLabel("QuickCaptureTheFlag")).toBe("CTF")
			t.expect(Model.modeLabel("QuickFreeForAll")).toBe("FFA")
			if QueueConfig.Playlists.DevSolo ~= nil then
				t.expect(Model.modeLabel("DevSolo")).toBe("SOLO")
			end
			t.expect(Model.modeLabel("Solo1", botsAfterConfig())).toBe("SOLO")
			t.expect(Model.modeLabel("Nope")).toBe("MATCH")
		end)

		t.it("queues only known, queueable playlists (Studio-only ones in Studio)", function()
			t.expect(Model.canQueue("Duels1v1", false)).toBe(true)
			t.expect(Model.canQueue("Custom", true)).toBe(false)
			t.expect(Model.canQueue("Nope", true)).toBe(false)
			t.expect(Model.canQueue("DevDummy", false)).toBe(false)
			t.expect(Model.canQueue("DevDummy", true)).toBe(true)
		end)

		t.it("reads ADDING BOTS... with CompetitiveFill BotsAfter (Duels, last bot stage) or past a RealPlayerWait", function()
			local fill = QueueConfig.Matchmaking.CompetitiveFill
			-- (real players first 2026-11-06) the live Duels and arcade cards read it once the wait for a real opponent ran out
			local wait = QueueConfig.Matchmaking.RealPlayerWait
			if fill == "RealFirst" then
				t.expect(Model.botsAfter("Duels1v1")).toBe(wait)
				t.expect(Model.botsAfter("Duels4v4")).toBe(wait)
				local live = Model.new()
				Model.join(live, "Duels1v1", 1)
				Model.status(live, { State = "Searching", QueueId = "Duels1v1", SearchStartedAt = 1000 }, 1.1, 1000)
				t.expect(Model.step(live, 2, 1000 + wait - 1)).toBeNil()
				t.expect((Model.step(live, 3, 1000 + wait) :: any).Kind).toBe("AddingBots")
			elseif fill ~= "BotsAfter" then
				t.expect(Model.botsAfter("Duels1v1")).toBeNil()
			end
			if QueueConfig.Matchmaking.ArcadeRealPlayerFirst then
				t.expect(Model.botsAfter("QuickTeamDeathmatch")).toBe(wait)
				t.expect(Model.botsAfter("QuickFreeForAll")).toBe(wait)
			end
			t.expect(Model.botsAfter("DevSolo")).toBeNil() -- a Solo playlist never searches
			local cfg = botsAfterConfig()
			t.expect(Model.botsAfter("Duels2v2", cfg)).toBe(20)
			t.expect(Model.botsAfter("QuickTeamDeathmatch", cfg)).toBeNil()
			t.expect(Model.botsAfter("Solo1", cfg)).toBeNil()
			local m = Model.new()
			Model.join(m, "Duels2v2", 1, cfg)
			Model.status(m, { State = "Searching", QueueId = "Duels2v2", SearchStartedAt = 1000 }, 1.1, 1000, cfg)
			t.expect(Model.step(m, 5, 1019, cfg)).toBeNil()
			local out = Model.step(m, 6, 1020, cfg)
			t.expect(out.Kind).toBe("AddingBots")
			local v = Model.view(m, 6, 1020, cfg)
			t.expect(v.Status).toBe("ADDING BOTS...")
			t.expect(v.Timer).toBe("0:20")
			t.expect(v.CanCancel).toBe(true)
		end)

		t.it("has a text for every reason, a short red line for the banner, and silent reasons", function()
			for _, reason in { "InRound", "Deployed", "MatchServer", "Cooldown", "TeleportRetry", "TeleportFailed", "Full", "RotationRunning", "SearchTimeout", "NoResponse", "ReserveFailed", "RecordFailed", "NoMatchPlace", "NoMapForMode" } do
				t.expect(Model.knownReasons()[reason]).never.toBeNil()
			end
			t.expect(Model.noteText("InRound")).toBe("LEAVE THE ROUND")
			t.expect(Model.noteText("Cooldown")).toBe("WAIT A MOMENT")
			t.expect(Model.noteText("Left")).toBeNil()
			t.expect(Model.noteText("Deployed")).toBeNil()
			t.expect(Model.noteText("Whatever")).toBe("TRY AGAIN")
			t.expect(Model.isTransient("Requeued")).toBe(true)
		end)

		t.it("searches, counts from SearchStartedAt, cancels at once and ignores the stale status of the left queue", function()
			local m = Model.new()
			t.expect(Model.join(m, "Duels1v1", 10).Kind).toBe("Requested")
			t.expect(m.State).toBe("Requesting")
			t.expect(Model.join(m, "Duels1v1", 10.1)).never.toBeNil() -- (still a request: no search yet)
			local out = Model.status(m, { State = "Searching", QueueId = "Duels1v1", SearchStartedAt = 1000 }, 10.2, 1000)
			t.expect(out.Kind).toBe("Started")
			t.expect(out.Land).toBe(true)
			t.expect(Model.join(m, "Duels1v1", 11)).toBeNil() -- that search is already running
			t.expect(Model.view(m, 15, 1045.4).Timer).toBe("0:45")
			local leave = Model.leave(m, 16, 1046)
			t.expect(leave.Kind).toBe("Cancelled")
			local v = Model.view(m, 16, 1050)
			t.expect(v.Status).toBe("CANCELLED")
			t.expect(v.Color).toBe("Red")
			t.expect(v.Timer).toBe("0:46") -- frozen
			t.expect(v.CanCancel).toBe(false)
			t.expect(Model.status(m, { State = "Searching", QueueId = "Duels1v1", SearchStartedAt = 1000 }, 16.1, 1046)).toBeNil()
			t.expect(Model.status(m, { State = "Idle", QueueId = "Duels1v1", Reason = "Left" }, 16.2, 1046)).toBeNil()
			t.expect(Model.step(m, 16 + Model.CancelHold + Model.DryTime - 0.01, 1047)).toBeNil()
			t.expect(Model.step(m, 16 + Model.CancelHold + Model.DryTime + 0.01, 1047).Kind).toBe("Gone")
			t.expect(m.State).toBe("Idle")
		end)

		t.it("switches the search with one request (B10) and keeps it when the switch is refused", function()
			local m = Model.new()
			Model.join(m, "Duels1v1", 1)
			Model.status(m, { State = "Searching", QueueId = "Duels1v1", SearchStartedAt = 1000 }, 1.1, 1000)
			t.expect(Model.join(m, "Duels2v2", 3).Kind).toBe("Requested")
			t.expect(m.State).toBe("Searching")
			t.expect(Model.view(m, 3, 1003).Mode).toBe("1V1") -- the old search stays on the banner until the server says
			t.expect(Model.status(m, { State = "Idle", QueueId = "Duels1v1", Reason = "Requeued" }, 3.1, 1003)).toBeNil()
			local out = Model.status(m, { State = "Searching", QueueId = "Duels2v2", SearchStartedAt = 1003 }, 3.2, 1003)
			t.expect(out.Kind).toBe("Switched")
			t.expect(out.From).toBe("Duels1v1")
			t.expect(Model.view(m, 3.2, 1003).Mode).toBe("2V2")
			t.expect(Model.view(m, 3.2, 1003).Timer).toBe("0:00")
			-- a refused switch: the running search stays
			Model.join(m, "QuickTeamDeathmatch", 5)
			local refused = Model.status(m, { State = "Searching", QueueId = "Duels2v2", SearchStartedAt = 1003, Reason = "PartyTooLarge" }, 5.1, 1005)
			t.expect(refused.Kind).toBe("Refused")
			t.expect(refused.QueueId).toBe("QuickTeamDeathmatch")
			t.expect(m.QueueId).toBe("Duels2v2")
			t.expect(m.State).toBe("Searching")
		end)

		t.it("MATCH FOUND! freezes the clock, TELEPORTING... follows 1.2 s later, then the teleport phases and a failure", function()
			local m = Model.new()
			Model.join(m, "Duels2v2", 1)
			Model.status(m, { State = "Searching", QueueId = "Duels2v2", SearchStartedAt = 1000 }, 1.1, 1000)
			local out = Model.status(m, { State = "Found", QueueId = "Duels2v2" }, 10, 1012)
			t.expect(out.Kind).toBe("Found")
			t.expect(Model.matchFound(m, { MatchId = "M", ModeId = "Duel", MapId = "Starter2v2", Teleporting = true, QueueId = "Duels2v2" }, 10.05, 1012)).toBeNil()
			t.expect(m.Found.MapId).toBe("Starter2v2")
			local v = Model.view(m, 10.1, 1013)
			t.expect(v.Status).toBe("MATCH FOUND!")
			t.expect(v.Color).toBe("Lime")
			t.expect(v.Timer).toBe("0:12")
			t.expect(v.CanCancel).toBe(false)
			t.expect(Model.leave(m, 10.2, 1013)).toBeNil() -- a formed match can't be cancelled
			t.expect(Model.join(m, "Duels1v1", 10.3).Kind).toBe("Refused")
			t.expect(Model.step(m, 11.15, 1013)).toBeNil()
			t.expect(Model.step(m, 11.25, 1013).Kind).toBe("Teleporting")
			t.expect(Model.view(m, 11.3, 1013).Status).toBe("TELEPORTING...")
			t.expect(Model.status(m, { State = "Joining", QueueId = "Duels2v2" }, 13, 1015).Kind).toBe("Joining")
			t.expect(Model.status(m, { State = "Joining", QueueId = "Duels2v2", Reason = "TeleportRetry" }, 14, 1016).Kind).toBe("Retry")
			local failed = Model.status(m, { State = "Searching", QueueId = "Duels2v2", SearchStartedAt = 1000, Reason = "TeleportFailed" }, 20, 1022)
			t.expect(failed.Kind).toBe("TeleportFailed")
			t.expect(m.State).toBe("Searching")
			t.expect(Model.view(m, 20.5, 1022.5).Status).toBe("SEARCHING AGAIN...")
			t.expect(Model.view(m, 20.5, 1022.5).Timer).toBe("0:22") -- the original start time
			t.expect(Model.view(m, 20 + Model.AgainHold + 0.1, 1025).Status).toBe("MATCHMAKING...")
		end)

		t.it("an in-server match (Teleporting = false) stays on MATCH FOUND! and leaves when the server says Idle", function()
			local m = Model.new()
			Model.join(m, "Duels1v1", 1)
			Model.status(m, { State = "Searching", QueueId = "Duels1v1", SearchStartedAt = 1000 }, 1.1, 1000)
			Model.matchFound(m, { MatchId = "M", ModeId = "Duel", MapId = "X", Teleporting = false }, 2, 1001)
			t.expect(m.State).toBe("Found")
			t.expect(Model.step(m, 9, 1008)).toBeNil()
			t.expect(Model.status(m, { State = "Idle", QueueId = "Duels1v1" }, 9, 1008).Kind).toBe("Done")
			t.expect(m.State).toBe("Idle")
		end)

		t.it("a Solo playlist shows STARTING... (no search, no clock) and teleports once the banner has landed", function()
			local cfg = botsAfterConfig()
			local m = Model.new()
			Model.join(m, "Solo1", 1, cfg)
			t.expect(m.Solo).toBe(true)
			local found = Model.matchFound(m, { MatchId = "S", ModeId = "Duel", MapId = "Starter1v1", Teleporting = true, QueueId = "Solo1" }, 1.2, 1000, cfg)
			t.expect(found.Kind).toBe("Found")
			t.expect(found.Land).toBe(true)
			local v = Model.view(m, 1.3, 1009, cfg)
			t.expect(v.State).toBe("Starting")
			t.expect(v.Status).toBe("STARTING...")
			t.expect(v.Mode).toBe("SOLO")
			t.expect(v.Timer).toBe("0:00")
			t.expect(Model.step(m, 2.2, 1010, cfg)).toBeNil() -- landed 1.0 s ago: STARTING... stays
			t.expect(Model.step(m, 2.31, 1010, cfg).Kind).toBe("Teleporting")
		end)

		t.it("a refused join lands its red line and is gone after NoteHold; an unanswered request times out", function()
			local m = Model.new()
			Model.join(m, "QuickTeamDeathmatch", 1)
			local out = Model.status(m, { State = "Idle", QueueId = "QuickTeamDeathmatch", Reason = "InRound" }, 1.2, 1000)
			t.expect(out.Kind).toBe("Refused")
			t.expect(out.Land).toBe(true)
			local v = Model.view(m, 1.3, 1000)
			t.expect(v.Status).toBe("LEAVE THE ROUND")
			t.expect(v.Color).toBe("Red")
			t.expect(v.Mode).toBe("TDM")
			t.expect(Model.step(m, 1.2 + Model.NoteHold + Model.DryTime + 0.01, 1003).Kind).toBe("Gone")
			local late = Model.new()
			Model.join(late, "Duels1v1", 1)
			t.expect(Model.step(late, 6.9, 1000)).toBeNil()
			local timeout = Model.step(late, 7.1, 1000)
			t.expect(timeout.Kind).toBe("Refused")
			t.expect(timeout.Reason).toBe("NoResponse")
			t.expect(Model.view(late, 7.2, 1000).Status).toBe("NO ANSWER")
		end)

		t.it("GetState's shape (CONTRACT)", function()
			local m = Model.new()
			Model.join(m, "Duels1v1", 1)
			Model.status(m, { State = "Searching", QueueId = "Duels1v1", SearchStartedAt = 1234 }, 1.1, 1234)
			t.expect(Model.public(m)).toEqual({ State = "Searching", QueueId = "Duels1v1", StartedAt = 1234, Reason = nil })
		end)
	end)

	if template() == nil then
		t.skip("MatchmakingScreen template (neither StarterGui.UI.MatchmakingScreen nor Drafts.MatchmakingScreen_Banner is the banner)", function() end)
		return
	end

	----------------------------------------------------------------------------------------------
	t.describe("MatchmakingScreen template (Figma 1160:242)", function()
		t.it("has the screen settings, the marks, the rollback switch and the standard Scaler", function()
			local gui = template() :: ScreenGui
			t.expect(gui:GetAttribute("Version")).toBe("MatchmakingBanner")
			t.expect(gui:GetAttribute("Figma")).toBe("1160:242 Matchmaking Banner (LobbyHUDNew 1049:606)")
			t.expect(gui:GetAttribute("DesignWidth")).toBe(1920)
			t.expect(gui:GetAttribute("DesignHeight")).toBe(1080)
			t.expect(gui:GetAttribute("Enabled") ~= false).toBe(true)
			t.expect(gui.Enabled).toBe(false)
			t.expect(gui.IgnoreGuiInset).toBe(true)
			t.expect(gui.ScreenInsets).toBe(Enum.ScreenInsets.DeviceSafeInsets)
			t.expect(gui.ZIndexBehavior).toBe(Enum.ZIndexBehavior.Sibling)
			t.expect(gui.ResetOnSpawn).toBe(false)
			local scaler = gui:FindFirstChild("Scaler")
			t.expect(scaler ~= nil and scaler:IsA("LocalScript")).toBe(true)
			t.expect(#(scaler :: any).Source).toBe(SCALER_BYTES)
			t.expect(sum((scaler :: any).Source)).toBe(SCALER_SUM)
		end)

		t.it("has the Figma parts, FredokaOne texts, the ✖ as a non-clipping ImageButton, all anchored 0.5 and nothing Active over the screen", function()
			local gui = template() :: ScreenGui
			local pose = "Screen.Banner.Pose."
			for _, path in { "OffsetShadow", "Panel", "Panel.Halftone", "Panel.Grain", "Panel.TopEdge", "Panel.Glow", "Panel.Band", "ModeIcon", "Mode", "Status", "Timer", "CancelBtn", "CancelBtn.Jelly", "CancelBtn.Jelly.Hi", "CancelBtn.Jelly.Label.Shadow", "CancelBtn.Jelly.Label.Text" } do
				t.expect(find(gui, pose .. path)).never.toBeNil()
			end
			for _, path in { "Mode", "Status", "Timer" } do
				local label = find(gui, pose .. path) :: TextLabel
				t.expect(label:IsA("TextLabel")).toBe(true)
				t.expect(label.FontFace.Family).toBe(Font.fromEnum(Enum.Font.FredokaOne).Family)
				t.expect(label.TextScaled).toBe(true)
			end
			local cancel = find(gui, pose .. "CancelBtn")
			t.expect(cancel:IsA("ImageButton")).toBe(true)
			t.expect(cancel.ClipsDescendants).toBe(false) -- UiFx's 44 px touch hit area is its child
			t.expect(find(gui, pose .. "CancelBtn.Jelly").ClipsDescendants).toBe(true)
			t.expect(find(gui, pose .. "Panel").ClipsDescendants).toBe(true)
			t.expect(find(gui, "Screen.Banner.Fit"):IsA("UIScale")).toBe(true)
			t.expect(find(gui, "Screen.Banner.Pose.Pose"):IsA("UIScale")).toBe(true)
			local off, active = 0, 0
			for _, d in gui:GetDescendants() do
				if d:IsA("GuiObject") then
					if d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
						off += 1
					end
					if d.Active and not d:IsA("GuiButton") then
						active += 1
					end
				end
			end
			t.expect(off).toBe(0)
			t.expect(active).toBe(0) -- (10-18 rule: no Active frame over the 3D view)
			t.expect(find(gui, "Screen").Active).toBe(false)
		end)

		t.it("places the banner at Figma (658, 60): 603.57 x 109.28, top centre, aspect-locked", function()
			local section = find(template() :: ScreenGui, "Screen.Banner") :: Frame
			t.expect(section.Position.X.Scale).toBeCloseTo((658 + 603.57 / 2) / 1920, 1e-4)
			t.expect(section.Position.Y.Scale).toBeCloseTo((60 + 109.28 / 2) / 1080, 1e-4)
			t.expect(section.Size.X.Scale).toBeCloseTo(603.57 / 1920, 1e-4)
			local aspect = section:FindFirstChildOfClass("UIAspectRatioConstraint") :: UIAspectRatioConstraint
			t.expect(aspect.AspectRatio).toBeCloseTo(603.57 / 109.28, 1e-3)
		end)
	end)

	----------------------------------------------------------------------------------------------
	t.describe("Banner binder", function()
		t.it("refuses a screen without the banner's parts", function()
			local gui = Instance.new("ScreenGui")
			t.expect(Banner.bind(gui, {})).toBeNil()
			gui:Destroy()
		end)

		t.it("lands as an ink splat (B1): x0.2 -> 1.12 -> 1 by 0.92 s, -6° -> 0, the parts arrive in order", function()
			local gui = clone()
			local b = Banner.bind(gui, {})
			t.expect(b).never.toBeNil()
			t.expect(b:IsGone()).toBe(true)
			b:Land("2V2", "MATCHMAKING...", GREY, 0)
			local pose = find(gui, "Screen.Banner.Pose.Pose") :: UIScale
			t.expect(pose.Scale).toBeCloseTo(0.2, 1e-3)
			t.expect(find(gui, "Screen.Banner.Pose").Rotation).toBeCloseTo(-6, 1e-3)
			stepBinder(b, 0.36)
			t.expect(pose.Scale).toBeCloseTo(1.12, 0.01)
			t.expect(find(gui, "Screen.Banner.Pose.ModeIcon").ImageTransparency < 0.5).toBe(true)
			t.expect(find(gui, "Screen.Banner.Pose.CancelBtn").Visible).toBe(false) -- the ✖ lands last (+0.48)
			stepBinder(b, 0.6)
			t.expect(pose.Scale).toBeCloseTo(1, 1e-3)
			t.expect(find(gui, "Screen.Banner.Pose").Rotation).toBeCloseTo(0, 1e-3)
			t.expect(find(gui, "Screen.Banner.Pose.Mode").Text).toBe("2V2")
			t.expect(find(gui, "Screen.Banner.Pose.Timer").Text).toBe("0:00")
			t.expect(find(gui, "Screen.Banner.Pose.CancelBtn").Visible).toBe(true)
			t.expect(find(gui, "Screen.Banner.Pose.Status").TextTransparency).toBeCloseTo(0, 1e-3)
			t.expect(find(gui, "Screen.Banner.Pose.OffsetShadow").BackgroundTransparency).toBeCloseTo(0.56, 0.01)
			t.expect(find(gui, "Screen.Banner.Pose.Panel.Halftone").ImageTransparency).toBeCloseTo(0.91, 0.01)
			b:Destroy()
		end)

		t.it("cycles the dots 3x a second, punches the clock on each new second (B2) and stamps a new status", function()
			local gui = clone()
			local b = Banner.bind(gui, {})
			b:Land("1V1", "MATCHMAKING...", GREY, 0)
			stepBinder(b, 1)
			local status = find(gui, "Screen.Banner.Pose.Status") :: TextLabel
			local seen: { [string]: boolean } = {}
			for _ = 1, 24 do
				stepBinder(b, 1 / 24)
				seen[status.Text] = true
			end
			t.expect(seen["MATCHMAKING."] and seen["MATCHMAKING.."] and seen["MATCHMAKING..."]).toBe(true)
			local timerScale = find(gui, "Screen.Banner.Pose.Timer.Pose") :: UIScale
			b:SetTimer(1, false)
			stepBinder(b, 0.05)
			t.expect(timerScale.Scale > 1.05).toBe(true)
			stepBinder(b, 0.3)
			t.expect(timerScale.Scale).toBeCloseTo(1, 1e-3)
			t.expect(find(gui, "Screen.Banner.Pose.Timer").Text).toBe("0:01")
			b:SetTimer(2, true) -- frozen: no punch
			stepBinder(b, 0.05)
			t.expect(timerScale.Scale).toBeCloseTo(1, 1e-3)
			b:SetStatus("ADDING BOTS...", GREY)
			stepBinder(b, 1 / 60) -- the stamp starts at x1.3 and passes 1 on its way to 0.96
			t.expect((find(gui, "Screen.Banner.Pose.Status.Pose") :: UIScale).Scale > 1.1).toBe(true)
			stepBinder(b, 0.4)
			t.expect(string.sub(status.Text, 1, 11)).toBe("ADDING BOTS")
			b:Destroy()
		end)

		t.it("MATCH FOUND! (B7): punch, the lime band and edge glow, the ✖ dries away", function()
			local gui = clone()
			local b = Banner.bind(gui, {})
			b:Land("2V2", "MATCHMAKING...", GREY, 12)
			stepBinder(b, 1)
			b:SetStatus("MATCH FOUND!", LIME)
			b:Found()
			stepBinder(b, 0.1)
			t.expect(find(gui, "Screen.Banner.Pose.Panel.Band").Visible).toBe(true)
			t.expect(find(gui, "Screen.Banner.Pose.Panel.Glow").Visible).toBe(true)
			t.expect(same(find(gui, "Screen.Banner.Pose.Panel.TopEdge").BackgroundColor3, LIME)).toBe(true)
			t.expect(same(find(gui, "Screen.Banner.Pose.Status").TextColor3, LIME)).toBe(true)
			stepBinder(b, 0.6)
			t.expect(find(gui, "Screen.Banner.Pose.Panel.Band").Visible).toBe(false)
			t.expect(find(gui, "Screen.Banner.Pose.CancelBtn").Visible).toBe(false)
			t.expect(b:Press("CancelBtn")).toBe(false)
			stepBinder(b, 1)
			t.expect(find(gui, "Screen.Banner.Pose.Panel.Glow").Visible).toBe(false)
			t.expect(find(gui, "Screen.Banner.Pose.Panel.TopEdge").BackgroundTransparency).toBeCloseTo(0.94, 0.01)
			b:Destroy()
		end)

		t.it("the ✖ (B3 / B4): hover x1.1 + white 16 %, a press calls Cancel; the cancel shakes and dries away", function()
			local gui = clone()
			local cancels = 0
			local b = Banner.bind(gui, {
				Cancel = function()
					cancels += 1
				end,
			})
			b:Land("1V1", "MATCHMAKING...", GREY, 3)
			stepBinder(b, 1)
			b:Hover(true)
			stepBinder(b, 0.3)
			t.expect((find(gui, "Screen.Banner.Pose.CancelBtn.Jelly.Pose") :: UIScale).Scale).toBeCloseTo(1.1, 0.01)
			t.expect(find(gui, "Screen.Banner.Pose.CancelBtn.Jelly.Hi").BackgroundTransparency).toBeCloseTo(0.84, 0.01)
			b:Hover(false)
			stepBinder(b, 0.5)
			local restX = find(gui, "Screen.Banner.Pose").Position.X.Scale
			t.expect(b:Press("CancelBtn")).toBe(true)
			t.expect(cancels).toBe(1)
			b:SetStatus("CANCELLED", RED)
			b:Cancel()
			stepBinder(b, 0.1)
			t.expect(math.abs(find(gui, "Screen.Banner.Pose").Position.X.Scale - restX) > 1e-3).toBe(true) -- the shake
			t.expect(b:IsGone()).toBe(false)
			stepBinder(b, 0.85 + Banner.dryTime())
			t.expect(b:IsGone()).toBe(true)
			b:Destroy()
		end)

		t.it("flips the mode on a switch (B10) and docks x0.8 while a menu is open (B11); Dock = false never docks", function()
			local gui = clone()
			local b = Banner.bind(gui, {})
			b:Land("1V1", "MATCHMAKING...", GREY, 7)
			stepBinder(b, 1)
			b:SetMode("3V3")
			stepBinder(b, 0.05)
			t.expect(find(gui, "Screen.Banner.Pose.Mode").Text).toBe("1V1")
			stepBinder(b, 0.1)
			t.expect(find(gui, "Screen.Banner.Pose.Mode").Text).toBe("3V3")
			b:SetDock(true)
			stepBinder(b, 1.2)
			t.expect((find(gui, "Screen.Banner.Fit") :: UIScale).Scale).toBeCloseTo(0.8, 0.01)
			b:SetDock(false)
			stepBinder(b, 1.2)
			t.expect((find(gui, "Screen.Banner.Fit") :: UIScale).Scale).toBeCloseTo(1, 0.01)
			gui:SetAttribute("Dock", false)
			b:SetDock(true)
			stepBinder(b, 1.2)
			t.expect((find(gui, "Screen.Banner.Fit") :: UIScale).Scale).toBeCloseTo(1, 0.01)
			b:Destroy()
		end)

		t.it("lays out under Roblox's top bar, grows x1.2 on phones from its top and docks at y 10 (pure, B11 / B12)", function()
			local pc = Banner.layout(Vector2.new(1920, 1080), 0, 58, 0) :: any
			t.expect(pc.Phone).toBe(false)
			t.expect(pc.Scale).toBe(1)
			t.expect(pc.CentreY - pc.Height / 2).toBeCloseTo(64, 1e-3) -- 6 px under the 58 px bar (Figma: y 60)
			local tall = Banner.layout(Vector2.new(2560, 1440), 0, 58, 0) :: any
			t.expect(tall.CentreY - tall.Height / 2).toBeCloseTo(60 * 1440 / 1080, 1e-3) -- clear of the bar already
			local phone = Banner.layout(Vector2.new(844, 390), 0, 36, 0) :: any
			t.expect(phone.Phone).toBe(true)
			t.expect(phone.Scale).toBeCloseTo(1.2, 1e-6)
			t.expect(phone.CentreY - phone.Height * 1.2 / 2).toBeCloseTo(42, 1e-3)
			local docked = Banner.layout(Vector2.new(1920, 1080), 0, 58, 1) :: any
			t.expect(docked.Scale).toBeCloseTo(0.8, 1e-6)
			t.expect(docked.CentreY - docked.Height * 0.8 / 2).toBeCloseTo(10, 1e-3)
			t.expect(Banner.layout(Vector2.zero, 0, 58, 0)).toBeNil()
		end)
	end)

	----------------------------------------------------------------------------------------------
	t.describe("MatchmakingController", function()
		t.it("Join sends RequestJoinQueue (0.6 s apart, known playlists only); the land waits for a menu's Back", function()
			local r = rig()
			t.expect(Controller:Join("Duels2v2")).toBe(true)
			t.expect(r.Fired).toEqual({ "RequestJoinQueue Duels2v2" })
			t.expect(Controller:Join("Duels1v1")).toBe(false) -- 0.6 s spacing
			t.expect(Controller:Join("Nope")).toBe(false)
			t.expect(Controller:GetState().State).toBe("Requesting")
			run(r, 0.1)
			Controller:HandleStatus({ State = "Searching", QueueId = "Duels2v2", SearchStartedAt = r.State.Server })
			t.expect(has(r.Calls, "Show")).toBe(true)
			t.expect(Controller:Inspect().Landed).toBe(true)
			t.expect(has(r.Calls, "Prepare nil Duels2v2 nil nil")).toBe(true) -- the travel picture from the search start
			run(r, 1)
			t.expect(banner().ModeText).toBe("2V2")
			t.expect(banner().Timer).toBe("0:01")
			t.expect(Controller:GetState().State).toBe("Searching")
			t.expect(Controller:GetState().StartedAt).never.toBeNil()
			t.expect(has(r.States, "Requesting") and has(r.States, "Searching")).toBe(true)
			done(r)
		end)

		t.it("the ✖ leaves (RequestLeaveQueue {}), CANCELLED dries away and the screen hides", function()
			local r = rig()
			Controller:Join("Duels1v1")
			Controller:HandleStatus({ State = "Searching", QueueId = "Duels1v1", SearchStartedAt = r.State.Server })
			run(r, 1)
			t.expect(Controller:GetBinder():Press("CancelBtn")).toBe(true)
			t.expect(r.Fired[2]).toBe("RequestLeaveQueue nil")
			t.expect(Controller:GetState().State).toBe("Cancelled")
			run(r, 0.1)
			t.expect(banner().StatusText).toBe("CANCELLED")
			Controller:HandleStatus({ State = "Idle", QueueId = "Duels1v1", Reason = "Left" })
			run(r, 1.2)
			t.expect(Controller:GetState().State).toBe("Idle")
			t.expect(has(r.Calls, "Hide")).toBe(true)
			t.expect(Controller:Leave()).toBe(false) -- nothing to cancel
			done(r)
		end)

		t.it("MATCH FOUND! -> Prepare -> TELEPORTING... -> the wipe -> the banner leaves, TeleportScreen.Show under the cover -> the hole", function()
			local r = rig()
			Controller:Join("Duels2v2")
			Controller:HandleStatus({ State = "Searching", QueueId = "Duels2v2", SearchStartedAt = r.State.Server })
			run(r, 1)
			Controller:HandleStatus({ State = "Found", QueueId = "Duels2v2" })
			Controller:HandleMatchFound({ MatchId = "M7", ModeId = "Duel", MapId = "Starter2v2", Teleporting = true, QueueId = "Duels2v2", TeamSize = 2 })
			t.expect(has(r.Calls, "Prepare M7 Duels2v2 Starter2v2 2")).toBe(true)
			run(r, 0.1)
			t.expect(banner().StatusText).toBe("MATCH FOUND!")
			run(r, 1.15)
			t.expect(Controller:GetState().State).toBe("Teleporting")
			t.expect(has(r.Calls, "Wipe")).toBe(false)
			run(r, 0.95)
			t.expect(has(r.Calls, "Wipe")).toBe(true)
			t.expect(has(r.Calls, "TeleportShow Duels2v2")).toBe(false)
			local covered = r.State.Covered :: () -> ()
			covered()
			t.expect(has(r.Calls, "TeleportShow Duels2v2")).toBe(true)
			t.expect(Controller:Inspect().Landed).toBe(false)
			-- the banner is gone before Show (TeleportScreen.Show hides the screens still up and brings them back later)
			t.expect(indexOf(r.Calls, "Hide") > 0).toBe(true)
			t.expect(indexOf(r.Calls, "Hide") < indexOf(r.Calls, "TeleportShow Duels2v2")).toBe(true)
			run(r, 0.25)
			t.expect(has(r.Calls, "Release")).toBe(true)
			Controller:HandleStatus({ State = "Joining", QueueId = "Duels2v2" })
			Controller:HandleStatus({ State = "Joining", QueueId = "Duels2v2", Reason = "TeleportRetry" })
			t.expect(has(r.Calls, "Phase Joining") and has(r.Calls, "Phase Retry")).toBe(true)
			done(r)
		end)

		t.it("a failed teleport: SetPhase Failed (the teleport screen's own wipe back), the banner lands at its OnCovered searching again", function()
			local r = rig()
			Controller:Join("Duels1v1")
			local started = r.State.Server
			Controller:HandleStatus({ State = "Searching", QueueId = "Duels1v1", SearchStartedAt = started })
			run(r, 1)
			Controller:HandleMatchFound({ MatchId = "M", ModeId = "Duel", MapId = "Starter1v1", Teleporting = true, QueueId = "Duels1v1" })
			run(r, 2.2)
			local covered = r.State.Covered :: () -> ()
			covered()
			run(r, 0.3)
			Controller:HandleStatus({ State = "Searching", QueueId = "Duels1v1", SearchStartedAt = started, Reason = "TeleportFailed" })
			t.expect(has(r.Calls, "Phase Failed")).toBe(true)
			t.expect(Controller:Inspect().Landed).toBe(false)
			run(r, 0.4)
			t.expect(Controller:Inspect().Landed).toBe(false) -- waits for the teleport screen's cover
			local info = r.State.PhaseInfo
			t.expect(type(info) == "table" and type(info.OnCovered) == "function").toBe(true)
			info.OnCovered()
			t.expect(Controller:Inspect().Landed).toBe(true)
			run(r, 0.4)
			t.expect(has(r.Calls, "TeleportHide")).toBe(false) -- it takes itself away (its Failed wipe)
			local wipes = 0
			for _, call in r.Calls do
				if call == "Wipe" then
					wipes += 1
				end
			end
			t.expect(wipes).toBe(1) -- no second wipe of ours
			run(r, 0.5)
			t.expect(Controller:Inspect().Landed).toBe(true)
			t.expect(string.sub(banner().StatusText, 1, 15)).toBe("SEARCHING AGAIN")
			t.expect(banner().Seconds >= 4).toBe(true) -- the original start time
			t.expect(banner().Cancel).toBe(true)
			done(r)
		end)

		t.it("a failed teleport whose screen never calls OnCovered still lands the banner (FailLand at the latest)", function()
			local r = rig()
			Controller:Join("Duels1v1")
			Controller:HandleStatus({ State = "Searching", QueueId = "Duels1v1", SearchStartedAt = r.State.Server })
			run(r, 1)
			Controller:HandleMatchFound({ MatchId = "M", ModeId = "Duel", MapId = "Starter1v1", Teleporting = true, QueueId = "Duels1v1" })
			run(r, 2.2)
			local covered = r.State.Covered :: () -> ()
			covered()
			run(r, 0.3)
			Controller:HandleStatus({ State = "Searching", QueueId = "Duels1v1", SearchStartedAt = r.State.Server - 10, Reason = "TeleportFailed" })
			run(r, Controller.FailLand - 0.1)
			t.expect(Controller:Inspect().Landed).toBe(false)
			run(r, 0.2)
			t.expect(Controller:Inspect().Landed).toBe(true)
			done(r)
		end)

		t.it("without the teleport screen there is no wipe: the banner stays on TELEPORTING...", function()
			local r = rig()
			r.State.Teleport = false
			Controller:Join("Duels1v1")
			Controller:HandleStatus({ State = "Searching", QueueId = "Duels1v1", SearchStartedAt = r.State.Server })
			run(r, 0.5)
			Controller:HandleMatchFound({ MatchId = "M", ModeId = "Duel", MapId = "X", Teleporting = true, QueueId = "Duels1v1" })
			run(r, 3)
			t.expect(has(r.Calls, "Wipe")).toBe(false)
			t.expect(string.sub(banner().StatusText, 1, 11)).toBe("TELEPORTING")
			done(r)
		end)

		t.it("the Studio trip's arrival clears the banner; a refused join shows its line; match servers are inert", function()
			local r = rig()
			Controller:Join("Duels1v1")
			Controller:HandleStatus({ State = "Searching", QueueId = "Duels1v1", SearchStartedAt = r.State.Server })
			run(r, 0.5)
			Controller:HandleNotify({ Kind = "MatchTrip", Data = { Phase = "Arrive" } })
			t.expect(Controller:GetState().State).toBe("Idle")
			t.expect(Controller:Inspect().Landed).toBe(false)
			run(r, 1)
			t.expect(Controller:Join("QuickTeamDeathmatch")).toBe(true)
			Controller:HandleStatus({ State = "Idle", QueueId = "QuickTeamDeathmatch", Reason = "InRound" })
			run(r, 0.6)
			t.expect(banner().StatusText).toBe("LEAVE THE ROUND")
			t.expect(banner().ModeText).toBe("TDM")
			t.expect(banner().Cancel).toBe(false)
			run(r, 2.5)
			t.expect(Controller:GetState().State).toBe("Idle")
			r.State.Role = "Match"
			run(r, 1)
			t.expect(Controller:Join("Duels1v1")).toBe(false)
			Controller:HandleStatus({ State = "Searching", QueueId = "Duels1v1", SearchStartedAt = r.State.Server })
			t.expect(Controller:GetState().State).toBe("Idle")
			done(r)
		end)

		t.it("gamepad (D18): Up from the lobby's party invite button is the ✖ while the search can be cancelled, then it's restored", function()
			local r = rig()
			local invite = Instance.new("TextButton")
			local settings = Instance.new("TextButton")
			invite.NextSelectionUp = settings
			r.State.Invite = invite
			Controller:Join("Duels1v1")
			Controller:HandleStatus({ State = "Searching", QueueId = "Duels1v1", SearchStartedAt = r.State.Server })
			run(r, 1)
			local cancel = Controller:GetBinder():GetCancel()
			t.expect(invite.NextSelectionUp).toBe(cancel)
			t.expect(cancel.NextSelectionDown).toBe(invite)
			t.expect(Controller:Inspect().InviteLinked).toBe(true)
			Controller:HandleMatchFound({ MatchId = "M", ModeId = "Duel", MapId = "X", Teleporting = true, QueueId = "Duels1v1" })
			run(r, 0.1)
			t.expect(invite.NextSelectionUp).toBe(settings) -- MATCH FOUND!: nothing to cancel
			invite:Destroy()
			settings:Destroy()
			done(r)
		end)

		t.it("a join refused on the client (a playlist that can't be queued) lands NOT AVAILABLE, unless a search is up", function()
			local r = rig()
			t.expect(Controller:Join("Custom")).toBe(false)
			t.expect(#r.Fired).toBe(0)
			run(r, 0.6)
			t.expect(banner().StatusText).toBe("NOT AVAILABLE")
			t.expect(Controller:GetState().State).toBe("Cancelled")
			run(r, 2.6)
			t.expect(Controller:GetState().State).toBe("Idle")
			Controller:Join("Duels1v1")
			Controller:HandleStatus({ State = "Searching", QueueId = "Duels1v1", SearchStartedAt = r.State.Server })
			run(r, 1)
			t.expect(Controller:Join("Custom")).toBe(false)
			run(r, 0.1)
			t.expect(Controller:GetState().State).toBe("Searching") -- the running search is left alone
			t.expect(banner().ModeText).toBe("1V1")
			done(r)
		end)

		t.it("the rollback (gui attribute Enabled = false): searches still run, the banner never shows", function()
			local r = rig()
			r.Gui:SetAttribute("Enabled", false)
			Controller:Join("Duels1v1")
			Controller:HandleStatus({ State = "Searching", QueueId = "Duels1v1", SearchStartedAt = r.State.Server })
			run(r, 1)
			t.expect(Controller:GetState().State).toBe("Searching")
			t.expect(has(r.Calls, "Show")).toBe(false)
			t.expect(Controller:Inspect().Landed).toBe(false)
			done(r)
		end)
	end)

	----------------------------------------------------------------------------------------------
	t.describe("lobby wiring (matchmaking build)", function()
		t.it("LobbyController: the match-server gate, the SpawnAction action and Spawn's Direct option; the old menus stay silent", function()
			local lobby = (Controllers.LobbyController :: any).Source :: string
			t.expect(string.find(lobby, "ReplicatedStorage:GetAttribute(Keys.MatchmakingAttributes.ServerRole) ~= \"Match\"", 1, true) ~= nil).toBe(true)
			t.expect(string.find(lobby, "SpawnAction = function(): string", 1, true) ~= nil).toBe(true)
			t.expect(string.find(lobby, "function LobbyController:Spawn(options: { Direct: boolean? }?): boolean", 1, true) ~= nil).toBe(true)
			local hud = (Controllers.LobbyController.Screens.LobbyScreen.HudNew :: any).Source :: string
			t.expect(string.find(hud, "action == \"Matchmaking\"", 1, true) ~= nil).toBe(true)
			local menus = (Controllers.UIController.Menus :: any).Source :: string
			local _, statusAt = string.find(menus, "local function onQueueStatus(self: Menus, payload: any)", 1, true)
			t.expect(statusAt).never.toBeNil()
			t.expect(string.find(string.sub(menus, (statusAt :: number) + 1, (statusAt :: number) + 400), "if self._settingsOnly then", 1, true) ~= nil).toBe(true)
		end)
	end)
end
