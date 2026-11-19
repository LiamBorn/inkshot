--!nocheck
-- Quest banner preview (Edit mode): a script-free copy of the live GameplayHUDScreen (DisplayOrder 8) and of the live
-- QuestCompletedScreen (55) in StarterGui (non-Archivable), scaled by the game's UiScale, with the live QuestToast
-- stepped to the time in ServerStorage.DevTools' attribute QuestPreviewT (s after the banner starts; the coins are in at
-- QuestPreviewDone, default 2.8 -> it closes at 3.4). QuestPreviewClear = true only removes the copies.
local tools = game.ServerStorage.DevTools
for _, name in { "PreviewHud", "PreviewQuest" } do
	local old = game.StarterGui:FindFirstChild(name)
	if old then
		old:Destroy()
	end
end
if tools:GetAttribute("QuestPreviewClear") == true then
	tools:SetAttribute("QuestPreviewClear", nil)
	return "cleared"
end
local T = tools:GetAttribute("QuestPreviewT") or 1
local DONE = tools:GetAttribute("QuestPreviewDone") or 2.8
local F = loadstring(tools.FreshRequire.Source)().new()
local Client = game.StarterPlayer.StarterPlayerScripts.Client
local UiScale = F:Require(Client.UI.UiScale)
local QuestToast = F:Require(Client.Controllers.QuestController.QuestToast)
local UI = game.StarterGui.UI

local function copy(template, name, order)
	local gui = template:Clone()
	for _, d in gui:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
	gui.Name = name
	gui.Archivable = false
	gui.Enabled = true
	gui.DisplayOrder = order
	gui.Parent = game.StarterGui
	UiScale.Attach(gui)
	return gui
end

local hud = copy(UI.GameplayHUDScreen, "PreviewHud", 8)
local quest = copy(UI.QuestCompletedScreen, "PreviewQuest", 55)
quest.Enabled = false
local toast = QuestToast.bind(quest, {
	Show = function()
		quest.Enabled = true
	end,
	Hide = function()
		quest.Enabled = false
	end,
	CoverRoot = function()
		return hud.Screen
	end,
})
toast:Queue({ Key = "Preview", Text = "Win 3 rounds", Amount = 500, Kind = "Coins" }, 0)
toast:Done("Preview", DONE)
toast:Step(0)
if T > 0 then
	toast:Step(T)
end
local images = {}
for _, gui in { hud, quest } do
	for _, d in gui:GetDescendants() do
		if d:IsA("ImageLabel") or d:IsA("ImageButton") then
			table.insert(images, d)
		end
	end
end
game:GetService("ContentProvider"):PreloadAsync(images)
task.wait(0.2)
local seen = toast:Inspect()
local banner = quest.Screen.Banner
return string.format("t=%.2f phase=%s quest=%s banner %s at %s pop=%.3f clip=%.3f light=%.2f shine=%s", T, tostring(seen.Phase),
	tostring(quest.Enabled), tostring(banner.AbsoluteSize), tostring(banner.AbsolutePosition), banner.QuestPop.Scale,
	banner.Clip.Size.X.Scale, banner.Glow.Light.Transparency, tostring(banner.Clip.Shine.Visible))
