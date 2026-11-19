-- Edit-mode preview of the HUD's Splat reactions (reference/ui_motion): a non-archivable copy of the live
-- GameplayHUDScreen in StarterGui.UiMotionPreview driven by GameplayScreen + HudCallouts with fake data (as
-- Tests/Hud/HudScreens.spec). At t = 0 the viewer's team scores, the viewer gets a kill and "Double Splat" starts;
-- frames are stepped at 60 fps to DevTools attribute PreviewT and left shown for a capture.
local StarterGui = game:GetService("StarterGui")
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local dev = game.ServerStorage.DevTools
local F = loadstring(dev.FreshRequire.Source)()
local loader = F.new()
local Controllers = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHud = Controllers.UIController.MatchHud
local GameplayScreen = loader:Require(MatchHud.Screens.GameplayScreen)
local HudCallouts = loader:Require(MatchHud.Screens.HudCallouts)
local Store = loader:Require(MatchHud.Store)
local ScreenCloner = loader:Require(Controllers.UiScreens.ScreenCloner)
local Keys = loader:Require(ReplicatedStorage.Shared.Types.Keys)
local ATTR = Keys.CombatantAttributes

local old = StarterGui:FindFirstChild("UiMotionPreview")
if old then
	old:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = "UiMotionPreview"
folder.Archivable = false
folder.Parent = StarterGui
local gui = ScreenCloner.CloneScreen(StarterGui.UI.GameplayHUDScreen, folder, 200)
gui.Name = "HudPreview"
gui.Enabled = true

local store = Store.new()
store:SetTeam(1, "Lime", Color3.fromHex("#a6f01a"))
store:SetTeam(2, "Magenta", Color3.fromHex("#e02cd8"))
for id = 1, 16 do
	store:ApplyAttribute(id, ATTR.DisplayName, "P" .. id)
	store:ApplyAttribute(id, ATTR.TeamId, if id % 2 == 1 then 1 else 2)
	store:ApplyAttribute(id, ATTR.Kills, if id == 1 then 13 else 30 - id)
	store:ApplyAttribute(id, ATTR.Deaths, 2)
end
store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
for name, value in { [ATTR.HP] = 160, [ATTR.MaxHP] = 200, [ATTR.Ink] = 80, [ATTR.MaxInk] = 100, [ATTR.ActiveSlot] = 1, [ATTR.Ammo] = 20, [ATTR.MagSize] = 30, [ATTR.WeaponPrimary] = "InkAK", [ATTR.WeaponSecondary] = "InkPistol", [ATTR.WeaponUtility] = "InkGrenade" } do
	store:ApplyAttribute(1, name, value)
end
local serverNow = Workspace:GetServerTimeNow()
store:OnMatchState({ MatchId = "m1", Phase = "Playing", ModeId = "TeamDeathmatch", MapId = "TidewaterPlaza", MatchEndsAt = serverNow + 125, Overtime = false, Data = { ScoreLimit = 500 } })
store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 345 }, { Id = 2, Score = 290 } }, Combatants = {} })

local screen = GameplayScreen.new({ Gui = gui, Store = store })
local root = gui:FindFirstChild("Screen")
local callouts = HudCallouts.new(root)
pcall(function()
	ContentProvider:PreloadAsync({ gui })
end)
local function frame(now)
	return { Dt = 1 / 60, Now = now, ServerNow = serverNow, Device = "KeyboardMouse", Camera = Workspace.CurrentCamera }
end
local state = { Visible = true, Remaining = 120, Live = true, Overtime = false, SpecialReady = false, SpecialKey = "F" }
screen:Step(frame(-1))
callouts:Step(frame(-1), state)
-- t = 0: a point for the viewer's team, a kill for the viewer, a Double Splat
store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 346 }, { Id = 2, Score = 290 } }, Combatants = {} })
store:ApplyAttribute(1, ATTR.Kills, 14)
if callouts then
	callouts:Banner("Double Splat", "Chain", 0)
end
local T = dev:GetAttribute("PreviewT") or 0.3
local now = 0
while now <= T do
	screen:Step(frame(now))
	if callouts then
		callouts:Step(frame(now), state)
	end
	now += 1 / 60
end
return string.format("T=%.2f banner %s", T, tostring(callouts and callouts:Inspect().Banner))
