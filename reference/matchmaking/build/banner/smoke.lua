--!nocheck
-- smoke.lua (mm-banner): the real MatchmakingController (FreshRequire) on a non-Archivable clone of
-- StarterGui.UI.MatchmakingScreen in ServerStorage, with a fake clock / network / teleport screen / wipe. Drives a whole
-- search and returns the timeline. Nothing stays (the folder is destroyed; the controller is stopped).
local ServerStorage = game:GetService("ServerStorage")
local DevTools = ServerStorage.DevTools
local F = loadstring(DevTools.FreshRequire.Source)().new()
local Controllers = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
local C = F:Require(Controllers.MatchmakingController)

local folder = Instance.new("Folder")
folder.Name = "MatchmakingSmoke"
folder.Archivable = false
folder.Parent = ServerStorage
local gui = game.StarterGui.UI.MatchmakingScreen:Clone()
gui.Archivable = false
gui.Parent = folder

local clock, server = 100, 5000
local fired, calls = {}, {}
local covered = nil
local menus = false
C:Stop()
C:UseEnv({
	Clock = function() return clock end,
	ServerNow = function() return server end,
	Fire = function(name, payload) table.insert(fired, name .. ":" .. tostring(payload.QueueId)) end,
	Studio = function() return true end,
	Role = function() return "Lobby" end,
	Show = function() table.insert(calls, "Show") return true end,
	Hide = function() table.insert(calls, "Hide") return true end,
	Menus = function() return menus end,
	Teleport = function()
		return {
			Prepare = function(h) table.insert(calls, "Prepare:" .. tostring(h.MatchId) .. ":" .. tostring(h.MapId)) return nil end,
			Show = function(h) table.insert(calls, "TShow:" .. tostring(h.QueueId)) end,
			SetPhase = function(p) table.insert(calls, "Phase:" .. p) end,
			Hide = function() table.insert(calls, "THide") end,
		}
	end,
	Wipe = function(onCovered)
		table.insert(calls, "Wipe")
		covered = onCovered
		return { Release = function() table.insert(calls, "Release") end }
	end,
	Sound = function(cue) table.insert(calls, "Sound:" .. cue) end,
	Invite = function() return nil end,
})
C:Bind(gui)
local log = {}
local function step(seconds)
	for _ = 1, math.max(1, math.floor(seconds * 60 + 0.5)) do
		clock += 1 / 60
		server += 1 / 60
		C:Step(1 / 60)
	end
end
local function snap(label)
	local s = C:Inspect()
	local b = s.Banner or {}
	table.insert(log, string.format("%-22s state=%-11s landed=%-5s up=%-5s mode=%s status=%q timer=%s x=%s dock=%.2f scale=%.2f pose=%.2f rot=%.1f gone=%s",
		label, tostring(s.State and s.State.State), tostring(s.Landed), tostring(s.ScreenUp), tostring(b.ModeText), tostring(b.StatusText),
		tostring(b.Timer), tostring(b.Cancel), b.Dock or -1, b.Scale or -1, b.PoseScale or -1, b.Rotation or 0, tostring(b.Gone)))
end

local ok, err = pcall(function()
	snap("bound")
	table.insert(log, "join: " .. tostring(C:Join("Duels2v2")))
	table.insert(log, "join again (spaced): " .. tostring(C:Join("Duels2v2")))
	snap("requested")
	step(0.1)
	C:HandleStatus({ State = "Searching", QueueId = "Duels2v2", SearchStartedAt = server - 0.05 })
	snap("searching t0")
	step(0.3)
	snap("landing 0.3")
	step(1.0)
	snap("rest 1.3")
	step(2.0)
	snap("searching 3.3")
	menus = true
	step(1.0)
	snap("docked")
	menus = false
	step(1.0)
	snap("undocked")
	-- switch (B10)
	clock += 1
	C:HandleStatus({ State = "Idle", QueueId = "Duels2v2", Reason = "Requeued" })
	table.insert(log, "switch join: " .. tostring(C:Join("Duels3v3")))
	C:HandleStatus({ State = "Searching", QueueId = "Duels3v3", SearchStartedAt = server })
	step(0.1)
	snap("switched 0.1")
	step(0.5)
	snap("switched 0.6")
	-- MATCH FOUND!
	C:HandleStatus({ State = "Found", QueueId = "Duels3v3" })
	C:HandleMatchFound({ MatchId = "M1", ModeId = "Duel", MapId = "Starter3v3", Teleporting = true, QueueId = "Duels3v3", TeamSize = 3 })
	step(0.05)
	snap("found 0.05")
	step(0.5)
	snap("found 0.55")
	step(0.7)
	snap("teleporting 1.25")
	step(0.95)
	snap("wipe asked 2.2")
	if covered then covered() end
	step(0.1)
	snap("covered")
	step(0.3)
	snap("released")
	C:HandleStatus({ State = "Joining", QueueId = "Duels3v3" })
	C:HandleStatus({ State = "Joining", QueueId = "Duels3v3", Reason = "TeleportRetry" })
	step(0.1)
	C:HandleStatus({ State = "Searching", QueueId = "Duels3v3", SearchStartedAt = server - 40, Reason = "TeleportFailed" })
	step(1.6)
	snap("failed swap asked")
	if covered then covered() end
	step(0.5)
	snap("back searching")
	-- the ✖
	table.insert(log, "press: " .. tostring(C:GetBinder():Press("CancelBtn")))
	step(0.05)
	snap("cancel 0.05")
	C:HandleStatus({ State = "Idle", QueueId = "Duels3v3", Reason = "Left" })
	step(0.9)
	snap("cancel 0.95")
	step(0.5)
	snap("cancel 1.45")
	-- a refusal with nothing up
	clock += 1
	table.insert(log, "join TDM: " .. tostring(C:Join("QuickTeamDeathmatch")))
	C:HandleStatus({ State = "Idle", QueueId = "QuickTeamDeathmatch", Reason = "InRound" })
	step(0.5)
	snap("refused 0.5")
	step(2.5)
	snap("refused 3.0")
end)
local inspect = C:Inspect()
table.insert(log, "fired: " .. table.concat(fired, ", "))
table.insert(log, "calls: " .. table.concat(calls, ", "))
table.insert(log, "history: " .. table.concat(inspect.History, ", "))
table.insert(log, "warnings: " .. tostring(inspect.Warnings))
if not ok then table.insert(log, "ERROR " .. tostring(err)) end
C:Stop()
folder:Destroy()
return table.concat(log, "\n")
