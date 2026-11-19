-- audit-hud-ui round 4 #63 (Edit, read-only: a detached clone of the live template): StageMapScreen's own per-frame
-- cost with the map open, 600 frames at 60 Hz through the real binder (FreshRequire), Step and _stepInkShot timed.
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new()
local C = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
local Keys = F:Require(game.ReplicatedStorage.Shared.Types.Keys)
local Store = F:Require(C.UIController.MatchHud.Store)
local SMS = F:Require(C.UIController.MatchHud.Screens.StageMapScreen)
local ScreenCloner = F:Require(C.UiScreens.ScreenCloner)
local ATTR = Keys.CombatantAttributes
local store = Store.new()
store:SetTeam(1, "Lime", Color3.fromHex("#a6f01a"))
store:SetTeam(2, "Magenta", Color3.fromHex("#e02cd8"))
for id = 1, 8 do
	store:ApplyAttribute(id, ATTR.DisplayName, "P" .. id)
	store:ApplyAttribute(id, ATTR.TeamId, if id % 2 == 1 then 1 else 2)
end
store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
local now0 = workspace:GetServerTimeNow()
store:OnMatchState({ MatchId = "m1", Phase = "Playing", ModeId = "TeamDeathmatch", MapId = "TidewaterPlaza", MatchEndsAt = now0 + 120, Overtime = false, Data = {} })
local host = Instance.new("Folder")
local gui = ScreenCloner.CloneScreen(game.StarterGui.UI.StageMapScreen, host)
local screen = SMS.new(gui, store)
local origInk = SMS._stepInkShot
local inkT, inkN = 0, 0
SMS._stepInkShot = function(self, ...)
	local t0 = os.clock()
	origInk(self, ...)
	inkT += os.clock() - t0
	inkN += 1
end
local times = {}
for i = 1, 600 do
	local frame = { Now = 10 + i / 60, Dt = 1 / 60, ServerNow = now0 + i / 60, Device = "KeyboardMouse" }
	local t0 = os.clock()
	screen:Step(frame)
	times[i] = os.clock() - t0
end
SMS._stepInkShot = origInk
local function stats(a, b)
	local list = {}
	for i = a, b do
		table.insert(list, times[i])
	end
	table.sort(list)
	local total = 0
	for _, v in list do
		total += v
	end
	return string.format("mean %.1f us, median %.1f us, p95 %.1f us, max %.1f us", total / #list * 1e6, list[math.ceil(#list / 2)] * 1e6, list[math.ceil(#list * 0.95)] * 1e6, list[#list] * 1e6)
end
local view = screen:Inspect()
host:Destroy()
return string.format("design %s, close %s, bar %q | first 60 frames (entrance): %s | frames 61-600 (steady): %s | _stepInkShot: %d calls, mean %.1f us",
	tostring(view.Design), tostring(view.Close), tostring(view.Bar), stats(1, 60), stats(61, 600), inkN, if inkN > 0 then inkT / inkN * 1e6 else 0)
