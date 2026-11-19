-- preview_live.lua (Studio Edit, 2026-10-10): the HUD template under a copy of the live LeaderboardQuestsScreen driven
-- by MatchHud.Screens.LeaderboardScreen with 10 v 10 fake data (TestingMap's size; the viewer "LiamBorn" on Bravo), as
-- holding Tab shows it, for screen captures. Run it again to rebuild; "clean" as the first line's CLEAN = true removes it.
local CLEAN = false
local StarterGui = game:GetService("StarterGui")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
for _, name in { "LeaderboardPreviewHud", "LeaderboardPreview" } do
	local old = StarterGui:FindFirstChild(name)
	if old then
		old:Destroy()
	end
end
if CLEAN then
	return "cleaned"
end
local fresh = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new()
local Controllers = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHud = Controllers.UIController.MatchHud
local LeaderboardScreen = fresh:Require(MatchHud.Screens.LeaderboardScreen)
local Store = fresh:Require(MatchHud.Store)
local ScreenCloner = fresh:Require(Controllers.UiScreens.ScreenCloner)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local ATTR = Keys.CombatantAttributes

local templates = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
local hud = ScreenCloner.CloneScreen(templates:FindFirstChild("GameplayHUDScreen"), StarterGui)
hud.Name = "LeaderboardPreviewHud"
local board = ScreenCloner.CloneScreen(templates:FindFirstChild("LeaderboardQuestsScreen"), StarterGui)
board.Name = "LeaderboardPreview"
for _, gui in { hud, board } do
	gui.Archivable = false
	gui.Enabled = true
end
board.DisplayOrder = hud.DisplayOrder + 20
local root = hud:FindFirstChild("Screen")
for _, name in { "KillBanner", "Countdown", "Callout", "SpecialPrompt", "EnemyHealthbar", "IncomingShot", "EnemyInkBorder", "ToastSlot" } do
	local part = root:FindFirstChild(name)
	if part then
		part.Visible = false
	end
end

local store = Store.new()
store:SetTeam(1, "Alpha", Color3.fromRGB(255, 132, 24))
store:SetTeam(2, "Bravo", Color3.fromRGB(64, 120, 255))
local names = {
	"LiamBorn", "NightKiller", "racerRacer599", "InkMaster", "SquidKid", "Splashy", "TurfLord", "BlasterBob",
	"RollerQueen", "ChargerAce", "BombsAway", "DeepSea", "Wavebreaker", "Inkling22", "SplatZone", "TideRider",
	"CoralCrush", "Bot Mako", "Bot Urchin", "Bot Kelp",
}
for id = 1, 20 do
	store:ApplyAttribute(id, ATTR.DisplayName, names[id])
	store:ApplyAttribute(id, ATTR.TeamId, if id % 2 == 0 then 1 else 2)
	store:ApplyAttribute(id, ATTR.Kills, (id * 7) % 23)
	store:ApplyAttribute(id, ATTR.Deaths, (id * 5) % 11)
	store:ApplyAttribute(id, ATTR.Assists, (id * 3) % 9)
	if id >= 18 then
		store:ApplyAttribute(id, ATTR.Kind, "Bot")
	end
end
store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
store:OnMatchState({ MatchId = "preview", Phase = "Playing", ModeId = "TeamDeathmatch", MapId = "TestingMap", Overtime = false, Data = {} })

local screen = LeaderboardScreen.new(board, store)
screen:Step(false)
task.wait()
screen:Step(true)
task.wait()
local view = screen:Inspect()
local lines = { string.format("frames %d canvas %.2f y %.1f", view.Frames, view.Canvas, view.CanvasY) }
for _, section in view.Sections do
	table.insert(lines, string.format("%s %d rows, totals S%d K%d D%d A%d", tostring(section.Name), #section.Rows, section.Totals.Score, section.Totals.Kills, section.Totals.Deaths, section.Totals.Assists))
	for _, row in section.Rows do
		table.insert(lines, string.format("  %s %d %d %d %d%s", row.Name, row.Score, row.Kills, row.Deaths, row.Assists, if row.You then " (you)" else ""))
	end
end
return table.concat(lines, "\n")
