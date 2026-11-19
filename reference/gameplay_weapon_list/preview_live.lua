-- preview_live.lua (Studio Edit): a script-free copy of the live GameplayHUDScreen, driven by GameplayScreen with a
-- fake Store (the HudScreens.spec world: InkAK / InkPistol / InkGrenade, slot 2 in hand), three splats in the feed,
-- shown in the edit viewport for a screen capture. "GP2Preview" in StarterGui; run again with CLEAN = true to remove.
local CLEAN = false
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")
local old = StarterGui:FindFirstChild("GP2Preview")
if old ~= nil then
	old:Destroy()
end
if CLEAN then
	return "removed"
end
local fresh = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new()
local Controllers = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
local MH = Controllers.UIController.MatchHud
local GameplayScreen = fresh:Require(MH.Screens.GameplayScreen)
local Store = fresh:Require(MH.Store)
local ScreenCloner = fresh:Require(Controllers.UiScreens.ScreenCloner)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local ATTR = Keys.CombatantAttributes

local store = Store.new()
store:SetTeam(1, "Lime", Color3.fromHex("#a6f01a"))
store:SetTeam(2, "Magenta", Color3.fromHex("#e02cd8"))
local NAMES = { "Liam", "GamesChief08", "cartermvp", "xX_InkSlayer_Xx", "Bo", "SplatQueen", "P7", "P8" }
for id = 1, 8 do
	store:ApplyAttribute(id, ATTR.DisplayName, NAMES[id])
	store:ApplyAttribute(id, ATTR.TeamId, if id % 2 == 1 then 1 else 2)
	store:ApplyAttribute(id, ATTR.Kills, 10 - id)
end
store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
for name, value in {
	[ATTR.HP] = 160, [ATTR.MaxHP] = 200, [ATTR.Ink] = 80, [ATTR.MaxInk] = 100, [ATTR.ActiveSlot] = 1,
	[ATTR.Ammo] = 20, [ATTR.MagSize] = 30, [ATTR.WeaponPrimary] = "InkAK", [ATTR.WeaponSecondary] = "InkPistol",
	[ATTR.WeaponUtility] = "InkGrenade", [ATTR.SpecialCharge] = 0.5,
} :: { [string]: any } do
	store:ApplyAttribute(1, name, value)
end
local now = Workspace:GetServerTimeNow()
store:OnMatchState({ MatchId = "m1", Phase = "Playing", ModeId = "TeamDeathmatch", MapId = "TidewaterPlaza",
	MatchEndsAt = now + 125, Overtime = false, Data = { ScoreLimit = 100 } })
store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 34 }, { Id = 2, Score = 29 } }, Combatants = {} })

local host = Instance.new("Folder")
host.Name = "GP2Preview"
host.Archivable = false
local source = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui):FindFirstChild("GameplayHUDScreen")
local gui = ScreenCloner.CloneScreen(source, host)
gui.Enabled = true
gui.Parent = StarterGui -- rendered in the edit viewport
host.Parent = StarterGui
gui:SetAttribute("PreviewHost", host:GetFullName())
local screen = GameplayScreen.new({ Gui = gui, Store = store })
local function frame(t: number)
	return { Dt = 1 / 60, Now = t, ServerNow = Workspace:GetServerTimeNow(), Device = "KeyboardMouse", Camera = Workspace.CurrentCamera }
end
screen:Step(frame(1))
for index, pair in { { 1, 2, "InkAK" }, { 3, 4, "InkPistol" }, { 2, 5, "InkAK" } } do
	screen:OnElimination({ VictimId = pair[2], KillerId = pair[1], AssistIds = {}, SourceKind = "Weapon", WeaponId = pair[3],
		Position = Vector3.zero, ServerTime = index, Headshot = false }, 1)
end
for step = 1, 40 do
	screen:Step(frame(1 + step / 60))
	task.wait()
end
local view = screen:Inspect()
gui.Name = "GP2Preview"
host:Destroy()
return string.format("feed %s | panel %s %s | hints G=%s TAB=%s",
	table.concat(view.Feed, " / "), tostring(view.Panel and view.Panel.Weapon), tostring(view.Panel and view.Panel.Name),
	view.Hints["KeyBar.GrenadeShortcut.GrenadeKey"], view.Hints["KeyBar.LeaderboardShortcut.LeaderboardKey"])
