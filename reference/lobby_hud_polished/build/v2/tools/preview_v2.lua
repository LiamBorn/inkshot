-- (2026-11-05, build/v2) Edit preview of the drafts (or the live templates) bound to fresh copies of the binders on a fake
-- clock. _G.V2Preview.Open(which) with which = "draft" | "live"; .Set{ Zoom, FocusX, FocusY, Attrs }; .Run(s);
-- .Hot(tab, hot); .Corner(); .MM() (the Matching Bar binder); .Close(). Nothing it makes is Archivable.
if _G.V2Preview then
	pcall(_G.V2Preview.Close)
end
local StarterGui = game:GetService("StarterGui")
local Fresh = loadstring(game:GetService("ServerStorage").DevTools.FreshRequire.Source)().new()
local Controllers = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
local LS = Controllers.LobbyController.Screens.LobbyScreen
local HudPolished = Fresh:Require(LS.HudPolished)
local HudCorner = Fresh:Require(LS.HudCorner)
local UiFx = Fresh:Require(game.StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)
local MB = Fresh:Require(Controllers.MatchmakingController.Banner.MatchingBar)

local P = {}
local now = 1000
local gui, mm, binder, bar
local teardown: () -> ()
local function strip(g: Instance)
	for _, d in g:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
end
local function run(seconds: number)
	local frames = math.max(1, math.ceil(seconds * 60))
	for _ = 1, frames do
		now += seconds / frames
		if binder then
			binder:Step(now)
		end
		if bar then
			bar:Step(seconds / frames)
		end
	end
end
function P.Open(which: string)
	pcall(teardown)
	local UI = StarterGui.UI
	local lobbySrc = if which == "live" then UI.LobbyScreen else UI.Drafts.LobbyScreen_PolishedV2
	local mmSrc = if which == "live" then UI.MatchmakingScreen else UI.Drafts.MatchmakingScreen_MatchingBarV2
	gui = lobbySrc:Clone()
	gui.Name = "_V2Preview"
	gui.Archivable = false
	gui.Enabled = true
	gui.DisplayOrder = 100
	strip(gui)
	gui:SetAttribute("ForceDevice", "PC")
	gui.Parent = StarterGui
	mm = mmSrc:Clone()
	mm.Name = "_V2PreviewMM"
	mm.Archivable = false
	mm.Enabled = true
	mm.DisplayOrder = 101
	strip(mm)
	mm.Parent = StarterGui
	local actions = {
		Open = function() end,
		Deploy = function() end,
		Settings = function() end,
		Soon = function() end,
		Vote = function() end,
		Has = function()
			return true
		end,
		Focus = function()
			return false
		end,
		SpawnAction = function()
			return "Matchmaking"
		end,
	}
	binder = HudPolished.new(gui, actions, nil, { Clock = function()
		return now
	end, Players = false, CornerModule = HudCorner })
	binder:SetSpawn("Ready", true, "Press F")
	binder:SetCurrency(143959, 0)
	binder:SetRoster({
		{ Key = "1", Name = "InkDasher", Wins = 50 },
		{ Key = "2", Name = "SquidKid_7", Wins = 31 },
		{ Key = "3", Name = "Liam", Wins = 20, You = true },
	})
	bar = MB.bind(mm, {})
	if bar then
		bar:Land("1V1", "Matching...", Color3.new(1, 1, 1), 45)
	end
	run(3)
	task.wait()
	return "open " .. which .. ": lobby " .. tostring(gui.Screen.AbsoluteSize) .. ", bar bound " .. tostring(bar ~= nil)
end
function P.Set(o)
	o = o or {}
	for k, v in (o.Attrs or {}) do
		gui:SetAttribute(k, v)
	end
	local z = o.Zoom or 1
	for _, g in { gui, mm } do
		local screen = g.Screen
		screen.AnchorPoint = Vector2.new(0.5, 0.5)
		screen.Size = UDim2.fromScale(z, z)
		local ax, ay = o.FocusX or 0.5, o.FocusY or 1
		screen.Position = UDim2.fromScale(ax + (0.5 - ax) * z, ay + (0.5 - ay) * z)
	end
	mm.Enabled = o.Bar ~= false
	gui.Enabled = o.Lobby ~= false
	task.wait()
	binder:Refit(nil)
	run(o.Run or 1)
	task.wait()
	return tostring(gui.Screen.AbsoluteSize)
end
function P.Run(s: number)
	run(s)
end
function P.Hot(name: string, hot: boolean)
	local handle = UiFx.Get(gui.Screen.Hotbar.Categories[name .. "Btn"])
	handle.StateChanged:Fire(if hot then "Hot" else "Idle")
end
function P.Binder()
	return binder
end
function P.MM()
	return bar
end
teardown = function()
	pcall(function()
		binder:Destroy()
	end)
	pcall(function()
		bar:Destroy()
	end)
	for _, g in { gui, mm } do
		if g then
			g:Destroy()
		end
	end
	gui, mm, binder, bar = nil, nil, nil, nil
end
function P.Close()
	teardown()
	_G.V2Preview = nil
end
_G.V2Preview = P
return "V2Preview ready"
