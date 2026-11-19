-- preview_feed.lua (Studio Edit, 2026-10-11): the live HUD template under a copy of CombatTextScreen driven by the
-- live module with a stepped clock, for screen captures of the points feed's ink-splat motion. Returns a report.
-- Globals do not persist between execute_luau calls, so each call rebuilds: pass the scene through
-- ServerStorage.DevTools attributes FeedPreviewT (seconds after the first splat) and FeedPreviewScene.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local dev = game.ServerStorage.DevTools
for _, name in { "FeedPreviewHud", "FeedPreviewCombat" } do
	local old = StarterGui:FindFirstChild(name)
	if old then
		old:Destroy()
	end
end
local t = dev:GetAttribute("FeedPreviewT") or 0.5
local scene = dev:GetAttribute("FeedPreviewScene") or "head"
if scene == "clean" then
	return "cleaned"
end
local fresh = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new()
local Controllers = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
local CombatTextScreen = fresh:Require(Controllers.UIController.MatchHud.Screens.CombatTextScreen)
local ScreenCloner = fresh:Require(Controllers.UiScreens.ScreenCloner)
local KillRewards = require(ReplicatedStorage.Shared.Modes.KillRewards)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local InkSplat = fresh:Require(game.StarterPlayer.StarterPlayerScripts.Client.UI.InkSplat)
InkSplat.Configure({ Tier = function()
	return "High"
end })

local templates = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
local host = Instance.new("Folder")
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
for _, name in { "Actions", "KillBanner", "Countdown", "Callout", "SpecialPrompt", "EnemyHealthbar", "IncomingShot", "EnemyInkBorder", "ToastSlot", "Loadout" } do
	local part = root:FindFirstChild(name)
	if part then
		part.Visible = false
	end
end
local damage = combat.Screen:FindFirstChild("DamageNumbers")
if damage then
	damage.Visible = false
end
local screen = CombatTextScreen.new(combat)
local blue = Color3.fromRGB(47, 111, 255)
local events = {}
local dom = ProgressionConfig.KillBonuses.DominatingStreak
if scene == "head" then
	events = { { 0, "kill", "CoolChamp531", KillRewards.forSplat(true, 1, nil) } }
elseif scene == "dom" then
	events = { { 0, "kill", "CoolChamp531", KillRewards.forSplat(true, dom, nil) } }
elseif scene == "combo" then
	events = { { 0, "kill", "CoolChamp531", KillRewards.forSplat(true, 1, nil) }, { 1.0, "kill", "racerRacer599", KillRewards.forSplat(false, 2, nil) }, { 1.6, "assist" } }
end
local device = dev:GetAttribute("FeedPreviewDevice")
local zoomed = dev:GetAttribute("FeedPreviewZoomed") == true
local nextEvent = 1
local clock = 0
while clock <= t + 1e-6 do
	while events[nextEvent] ~= nil and events[nextEvent][1] <= clock + 1e-6 do
		local e = events[nextEvent]
		if e[2] == "kill" then
			screen:OnKill(nextEvent + 3, e[3], e[4], 10 + e[1], if dev:GetAttribute("FeedPreviewOrange") then nil else blue)
		else
			screen:OnAssist(nextEvent + 3, KillRewards.forAssist(nil), 10 + e[1], blue)
		end
		nextEvent += 1
	end
	screen:Step({ Dt = 1 / 60, Now = 10 + clock, Camera = workspace.CurrentCamera, Device = device, Zoomed = zoomed })
	clock += 1 / 60
end
screen:Step({ Dt = 1 / 60, Now = 10 + t, Camera = workspace.CurrentCamera, Device = device, Zoomed = zoomed })
local v = screen:Inspect()
local feed = combat.Screen.PointsFeed
return string.format(
	"t=%.2f scene=%s phase=%s pts=%s label=%q bonus=[%s] dim=%s tinted=%s drops=%s feed=(%d,%d %dx%d)",
	t,
	scene,
	tostring(v.FeedPhase),
	tostring(v.FeedPoints),
	tostring(v.FeedLabel),
	table.concat(v.FeedBonus, "; "),
	tostring(v.FeedDim),
	tostring(v.FeedTinted),
	tostring(v.FeedDroplets),
	feed.AbsolutePosition.X,
	feed.AbsolutePosition.Y,
	feed.AbsoluteSize.X,
	feed.AbsoluteSize.Y
)
