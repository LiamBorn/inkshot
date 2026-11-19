-- Edit-mode preview of the Missions binder on Drafts.PassScreen_Missions, else (after the swap) the live
-- UI.PassScreen (ms-screen, 2026-11-04; source switch 2026-11-05).
-- Run with execute_luau (Edit), then screen_capture; switch layouts with preview_device.lua; ALWAYS run
-- preview_close.lua afterwards. Needs Studio drawing (screen unlocked, Studio window visible): with the Mac's screen
-- locked, screen_capture answers "Target is not reachable (DMN_RSRVD_FOCUSED)".
local NAME = "MissionsPreview"
local DevTools = game:GetService("ServerStorage").DevTools
local req = loadstring(DevTools.FreshRequire.Source)().new()
local Missions = req:Require(game.StarterPlayer.StarterPlayerScripts.Client.Controllers.PassController.Missions)
local Fake = req:Require(game.ServerStorage.Tests.Lobby.MissionsFake)
if _G.MissionsPreview ~= nil then
	pcall(function()
		_G.MissionsPreview:Destroy()
	end)
	_G.MissionsPreview = nil
end
local old = game.StarterGui:FindFirstChild(NAME)
if old ~= nil then
	old:Destroy()
end
-- the draft until the lead's swap, then the live PassScreen (Version "Missions"; the swap moved the draft there)
local UI = game.StarterGui.UI
local drafts = UI:FindFirstChild("Drafts")
local source = if drafts ~= nil then drafts:FindFirstChild("PassScreen_Missions") else nil
if source == nil then
	local live = UI:FindFirstChild("PassScreen")
	if live ~= nil and live:GetAttribute("Version") == "Missions" then
		source = live
	end
end
if source == nil then
	return "no Missions template: neither UI.Drafts.PassScreen_Missions nor a Version=Missions UI.PassScreen"
end
local gui = source:Clone()
gui.Name = NAME
gui.Archivable = false
gui.Enabled = true
gui.DisplayOrder = 999
gui:SetAttribute("Topic", "Pass")
local minimal = gui:FindFirstChild("Minimal")
if minimal ~= nil then
	minimal.Visible = false
end
gui.Missions.Visible = true
gui.Parent = game.StarterGui
task.wait(0.1)
local NOW = 1762231560
local binder = Missions.bind(gui, {
	Back = function() print("[MissionsPreview] Back") end,
	Claim = function() return true end,
	Reset = function() return true end,
	Plus = function() return false end,
	Sound = function() end,
	Revealed = function() return true end,
	ServerNow = function() return NOW end,
	Input = function() return { Touch = false, TenFoot = false, Gamepad = false } end,
})
_G.MissionsPreview = binder
binder:SetData(Fake.sampleView(NOW), 143879, 0, NOW)
binder:Shown()
for _ = 1, 90 do
	binder:Step(1 / 60)
end
local s = binder:Inspect()
return "preview at " .. tostring(gui.Missions.AbsoluteSize) .. " phase=" .. s.Phase .. " device=" .. tostring(s.Device)
	.. " missing=" .. #s.Missing .. " warnings=" .. s.Warnings .. " ink=" .. tostring(s.InkLoaded)
