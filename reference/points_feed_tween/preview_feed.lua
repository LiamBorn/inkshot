-- preview_feed.lua (Studio Edit): the HUD template (as PC shows it: sample kill-feed pills, Settings K, the gun list,
-- the key bar) under a copy of CombatTextScreen driven by the module with a stepped clock, for screen captures of the
-- points feed's entrance. Run once to build (a splat with two bonus rows, name "racerRacer599"); then
-- _G.FeedPreviewAt(t) shows the feed t seconds after the splat; _G.FeedPreviewClean() removes everything.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
if _G.FeedPreviewClean then
	_G.FeedPreviewClean()
end
local fresh = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new()
local Controllers = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
local CombatTextScreen = fresh:Require(Controllers.UIController.MatchHud.Screens.CombatTextScreen)
local ScreenCloner = fresh:Require(Controllers.UiScreens.ScreenCloner)
local KillRewards = require(ReplicatedStorage.Shared.Modes.KillRewards)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)

local templates = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
local host = Instance.new("Folder")
host.Name = "FeedPreviewHost"
host.Archivable = false
local hud = ScreenCloner.CloneScreen(templates:FindFirstChild("GameplayHUDScreen"), host)
local combat = ScreenCloner.CloneScreen(templates:FindFirstChild("CombatTextScreen"), host)
for _, gui in { hud, combat } do
	gui.Enabled = true
	gui.Archivable = false
	gui.Parent = StarterGui
end
hud.Name = "FeedPreviewHud"
combat.Name = "FeedPreviewCombat"
combat.DisplayOrder = hud.DisplayOrder + 1
local root = hud:FindFirstChild("Screen")
for _, name in { "Loadout", "Actions", "KillBanner", "Countdown", "Callout", "SpecialPrompt", "EnemyHealthbar", "IncomingShot", "EnemyInkBorder", "ToastSlot" } do
	local part = root:FindFirstChild(name)
	if part then
		part.Visible = false
	end
end
for _, name in { "EmoteKey", "SlideKey", "InspectKey" } do
	local part = root.Controls:FindFirstChild(name)
	if part then
		part.Visible = false
	end
end
local damage = combat.Screen:FindFirstChild("DamageNumbers")
if damage then
	damage.Visible = false
end
local screen = CombatTextScreen.new(combat)
local reward = KillRewards.forSplat(true, ProgressionConfig.KillBonuses.DominatingStreak, nil)
screen:OnKill(4, "racerRacer599", reward, 0)
_G.FeedPreviewAt = function(t: number)
	screen:Step({ Dt = 1 / 60, Now = t, Camera = workspace.CurrentCamera })
	local view = screen:Inspect()
	return string.format("t=%.2f points %s reveal %s label %q", t, tostring(view.FeedPoints), tostring(view.FeedReveal), tostring(view.FeedLabel))
end
_G.FeedPreviewClean = function()
	for _, name in { "FeedPreviewHud", "FeedPreviewCombat" } do
		local gui = StarterGui:FindFirstChild(name)
		if gui then
			gui:Destroy()
		end
	end
	host:Destroy()
	_G.FeedPreviewAt = nil
	_G.FeedPreviewClean = nil
end
return "built"
