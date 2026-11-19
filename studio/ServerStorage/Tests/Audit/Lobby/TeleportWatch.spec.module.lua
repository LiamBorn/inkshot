--!strict
--[[
	Audit/Lobby/TeleportWatch (2026-11-12, audit fixes client_ui_lobby#7 #8 #9 #10; reference/audit_cleanup/audit-lobby-ui/
	CHANGES.md): the matchmaking banner's teleport hand-off can't strand the player.
	  #7: TELEPORTING... with no word from the server for MatchmakingModel.TeleportWatchdog s ends (TimedOut): the teleport
	      screen goes through its own failed wipe, the banner goes, Join works again (it was refused as InMatch for ever).
	      A Joining / Retry status starts the watch again.
	  #8: the server's Idle after the teleport screen is up resets the teleport flags; with a reason (a teleport given up)
	      the teleport screen goes too; without one (a match that goes on: the Studio trip) it stays for its arrival.
	  #9: a failed teleport while the lime wipe still closes releases the wipe and shows no teleport screen over the
	      search; the Studio trip's arrival releases a held wipe.
	  #10: a leave with no Idle back within RequestTimeout is sent once more (only once, and not after a confirmation).
	MatchmakingModel (pure) and the real MatchmakingController with a fake clock / network / teleport screen / wipe on a
	detached copy of the live MatchmakingScreen (the Lobby/Matchmaking.spec rig). Nothing is drawn and nothing stays.
]]

local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Controller = require(Controllers.MatchmakingController) :: any
local Model = require(Controllers.MatchmakingController.MatchmakingModel) :: any

local FOLDER = "AuditTeleportWatchSpec"

local function template(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("MatchmakingScreen") else nil
	return if live ~= nil and live:IsA("ScreenGui") then live else nil
end

local function has(list: { string }, value: string): boolean
	return table.find(list, value) ~= nil
end

local function count(list: { string }, value: string): number
	local n = 0
	for _, v in list do
		if v == value then
			n += 1
		end
	end
	return n
end

local function rig(): any?
	local live = template()
	if live == nil then
		return nil
	end
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder.Archivable = false
	folder.Parent = ServerStorage
	local gui = (live :: ScreenGui):Clone()
	gui.Archivable = false
	gui.Parent = folder
	local fired: { string } = {}
	local calls: { string } = {}
	local state: any = { Clock = 100, Server = 5000, Covered = nil, PhaseInfo = nil }
	local teleport = {
		Prepare = function(_hint: any)
			table.insert(calls, "Prepare")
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
			return "Lobby"
		end,
		Show = function(): boolean
			return true
		end,
		Hide = function(): boolean
			return true
		end,
		Menus = function(): boolean
			return false
		end,
		Teleport = function(): any
			return teleport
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
		Invite = function(): any
			return nil
		end,
		Under = function(): boolean
			return false
		end,
		Party = function(): number
			return 1
		end,
	})
	Controller:Bind(gui)
	return { Gui = gui, Folder = folder, Fired = fired, Calls = calls, State = state }
end

local function run(r: any, seconds: number)
	for _ = 1, math.max(1, math.floor(seconds * 60 + 0.5)) do
		r.State.Clock += 1 / 60
		r.State.Server += 1 / 60
		Controller:Step(1 / 60)
	end
end

-- a search, MATCH FOUND!, TELEPORTING..., the lime wipe started (not covered yet)
local function toWipe(r: any, queueId: string)
	Controller:Join(queueId)
	Controller:HandleStatus({ State = "Searching", QueueId = queueId, SearchStartedAt = r.State.Server })
	run(r, 1)
	Controller:HandleMatchFound({ MatchId = "M", ModeId = "Duel", MapId = "Starter1v1", Teleporting = true, QueueId = queueId })
	run(r, 2.2)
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

	t.describe("MatchmakingModel", function()
		t.it("#7: TELEPORTING... with no word for TeleportWatchdog s ends (TimedOut) and Join works again", function()
			t.expect(Model.TeleportWatchdog).toBe(30)
			local m = Model.new()
			Model.join(m, "Duels2v2", 1)
			Model.status(m, { State = "Searching", QueueId = "Duels2v2", SearchStartedAt = 1000 }, 1.1, 1000)
			Model.matchFound(m, { MatchId = "M", ModeId = "Duel", MapId = "X", Teleporting = true, QueueId = "Duels2v2" }, 10, 1012)
			t.expect(Model.step(m, 11.25, 1013).Kind).toBe("Teleporting")
			t.expect(Model.join(m, "Duels2v2", 12).Kind).toBe("Refused") -- InMatch while it teleports
			t.expect(Model.step(m, 11.25 + Model.TeleportWatchdog - 0.1, 1040)).toBeNil()
			local out = Model.step(m, 11.25 + Model.TeleportWatchdog + 0.01, 1041)
			t.expect(out.Kind).toBe("TimedOut")
			t.expect(out.QueueId).toBe("Duels2v2")
			t.expect(m.State).toBe("Idle")
			t.expect(Model.join(m, "Duels2v2", 50).Kind).toBe("Requested")
		end)

		t.it("#7: a Joining / Retry status from the server starts the watch again", function()
			local m = Model.new()
			Model.join(m, "Duels2v2", 1)
			Model.status(m, { State = "Searching", QueueId = "Duels2v2", SearchStartedAt = 1000 }, 1.1, 1000)
			Model.matchFound(m, { MatchId = "M", ModeId = "Duel", MapId = "X", Teleporting = true, QueueId = "Duels2v2" }, 10, 1012)
			Model.step(m, 11.25, 1013)
			t.expect(Model.status(m, { State = "Joining", QueueId = "Duels2v2" }, 30, 1030).Kind).toBe("Joining")
			t.expect(Model.step(m, 30 + Model.TeleportWatchdog - 0.1, 1059)).toBeNil()
			t.expect(Model.step(m, 30 + Model.TeleportWatchdog + 0.01, 1061).Kind).toBe("TimedOut")
		end)

		t.it("#7: an in-server match (Teleporting = false) waits on MATCH FOUND! for the server, as before", function()
			local m = Model.new()
			Model.join(m, "Duels1v1", 1)
			Model.status(m, { State = "Searching", QueueId = "Duels1v1", SearchStartedAt = 1000 }, 1.1, 1000)
			Model.matchFound(m, { MatchId = "M", ModeId = "Duel", MapId = "X", Teleporting = false }, 2, 1001)
			t.expect(Model.step(m, 2 + Model.TeleportWatchdog + 5, 1040)).toBeNil()
			t.expect(m.State).toBe("Found")
		end)

		t.it("#10: an unconfirmed leave asks to be sent again once, after RequestTimeout; a confirmed one never", function()
			local m = Model.new()
			Model.join(m, "Duels1v1", 1)
			Model.status(m, { State = "Searching", QueueId = "Duels1v1", SearchStartedAt = 1000 }, 1.1, 1000)
			t.expect(Model.leave(m, 2, 1001).Kind).toBe("Cancelled")
			t.expect(Model.step(m, 2 + Model.CancelHold + Model.DryTime + 0.01, 1002).Kind).toBe("Gone")
			t.expect(Model.step(m, 2 + Model.RequestTimeout - 0.1, 1007)).toBeNil()
			local again = Model.step(m, 2 + Model.RequestTimeout + 0.01, 1008)
			t.expect(again.Kind).toBe("LeaveAgain")
			t.expect(Model.step(m, 30, 1030)).toBeNil()
			local c = Model.new()
			Model.join(c, "Duels1v1", 1)
			Model.status(c, { State = "Searching", QueueId = "Duels1v1", SearchStartedAt = 1000 }, 1.1, 1000)
			Model.leave(c, 2, 1001)
			t.expect(Model.status(c, { State = "Idle", QueueId = "Duels1v1", Reason = "Left" }, 2.2, 1001)).toBeNil()
			for at = 2.5, 12, 0.5 do
				local out = Model.step(c, at, 1001 + at)
				t.expect(out == nil or out.Kind ~= "LeaveAgain").toBe(true)
			end
		end)

		t.it("#10: a new search after the cancel is never left by the resend", function()
			local m = Model.new()
			Model.join(m, "Duels1v1", 1)
			Model.status(m, { State = "Searching", QueueId = "Duels1v1", SearchStartedAt = 1000 }, 1.1, 1000)
			Model.leave(m, 2, 1001)
			Model.join(m, "QuickTeamDeathmatch", 3)
			for at = 3.5, 12, 0.5 do
				local out = Model.step(m, at, 1001 + at)
				t.expect(out == nil or out.Kind ~= "LeaveAgain").toBe(true)
			end
		end)
	end)

	t.describe("MatchmakingController", function()
		t.it("#7: no word in TELEPORTING...: the teleport screen goes (its failed wipe), the banner goes, Join works", function()
			local r = rig()
			if r == nil then
				return
			end
			toWipe(r, "Duels1v1")
			t.expect(has(r.Calls, "Wipe")).toBe(true)
			r.State.Covered()
			t.expect(has(r.Calls, "TeleportShow Duels1v1")).toBe(true)
			run(r, Model.TeleportWatchdog + 0.5)
			t.expect(has(r.Calls, "Phase Failed")).toBe(true)
			t.expect(Controller:GetState().State).toBe("Idle")
			local info = Controller:Inspect()
			t.expect(info.TeleportShown).toBe(false)
			t.expect(info.Prepared).toBe(false)
			t.expect(Controller:Join("Duels1v1")).toBe(true)
		end)

		t.it("#9: a failed teleport while the lime wipe closes: the wipe is released, no teleport screen over the search", function()
			local r = rig()
			if r == nil then
				return
			end
			toWipe(r, "Duels1v1")
			t.expect(has(r.Calls, "Wipe")).toBe(true)
			t.expect(has(r.Calls, "Release")).toBe(false)
			Controller:HandleStatus({ State = "Searching", QueueId = "Duels1v1", SearchStartedAt = r.State.Server - 5, Reason = "TeleportFailed" })
			t.expect(has(r.Calls, "Release")).toBe(true)
			r.State.Covered() -- the wipe covers after all
			t.expect(has(r.Calls, "TeleportShow Duels1v1")).toBe(false)
			t.expect(Controller:Inspect().TeleportShown).toBe(false)
			t.expect(Controller:GetState().State).toBe("Searching")
		end)

		t.it("#9: the Studio trip's arrival releases a wipe that is still held", function()
			local r = rig()
			if r == nil then
				return
			end
			toWipe(r, "Duels1v1")
			r.State.Covered()
			t.expect(has(r.Calls, "Release")).toBe(false) -- the hole opens ReleaseHold s after the cover
			Controller:HandleNotify({ Kind = "MatchTrip", Data = { Phase = "Arrive" } })
			t.expect(has(r.Calls, "Release")).toBe(true)
			t.expect(Controller:GetState().State).toBe("Idle")
		end)

		t.it("#8: the server's Idle with a reason after the teleport screen is up takes it down and resets the flags", function()
			local r = rig()
			if r == nil then
				return
			end
			toWipe(r, "Duels1v1")
			r.State.Covered()
			run(r, 0.5)
			Controller:HandleStatus({ State = "Idle", QueueId = "Duels1v1", Reason = "TeleportFailed" })
			t.expect(has(r.Calls, "Phase Failed")).toBe(true)
			local info = Controller:Inspect()
			t.expect(info.TeleportShown).toBe(false)
			t.expect(info.Prepared).toBe(false)
			t.expect(Controller:GetState().State).toBe("Idle")
		end)

		t.it("#8: the server's Idle without a reason (a match that goes on) keeps the teleport screen, resets the flags", function()
			local r = rig()
			if r == nil then
				return
			end
			toWipe(r, "Duels1v1")
			r.State.Covered()
			run(r, 0.5)
			Controller:HandleStatus({ State = "Idle", QueueId = "Duels1v1" })
			t.expect(has(r.Calls, "Phase Failed")).toBe(false)
			t.expect(has(r.Calls, "TeleportHide")).toBe(false)
			t.expect(Controller:Inspect().TeleportShown).toBe(false)
			t.expect(Controller:Inspect().Prepared).toBe(false)
		end)

		t.it("#10: a leave the server never confirms is sent once more after RequestTimeout", function()
			local r = rig()
			if r == nil then
				return
			end
			Controller:Join("Duels1v1")
			Controller:HandleStatus({ State = "Searching", QueueId = "Duels1v1", SearchStartedAt = r.State.Server })
			run(r, 1)
			t.expect(Controller:Leave()).toBe(true)
			t.expect(count(r.Fired, "RequestLeaveQueue nil")).toBe(1)
			run(r, Model.RequestTimeout + 0.3)
			t.expect(count(r.Fired, "RequestLeaveQueue nil")).toBe(2)
			run(r, Model.RequestTimeout + 0.3)
			t.expect(count(r.Fired, "RequestLeaveQueue nil")).toBe(2)
		end)

		t.it("#10: a confirmed leave is not sent again", function()
			local r = rig()
			if r == nil then
				return
			end
			Controller:Join("Duels1v1")
			Controller:HandleStatus({ State = "Searching", QueueId = "Duels1v1", SearchStartedAt = r.State.Server })
			run(r, 1)
			Controller:Leave()
			Controller:HandleStatus({ State = "Idle", QueueId = "Duels1v1", Reason = "Left" })
			run(r, Model.RequestTimeout + 0.5)
			t.expect(count(r.Fired, "RequestLeaveQueue nil")).toBe(1)
		end)
	end)
end
