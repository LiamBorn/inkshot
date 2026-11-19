-- Size pass (2026-11-03) Edit preview: a clone of the live UI.LobbyScreen bound to fresh copies of HudPolished +
-- HudCorner on a fake clock, with a fake 5-player list. _G.SizePreview.Set{ Zoom = z, Attrs = {...} } re-lays it;
-- _G.SizePreview.Close() removes everything. Nothing it makes is Archivable.
if _G.SizePreview then
	pcall(_G.SizePreview.Close)
end
local StarterGui = game:GetService("StarterGui")
local Fresh = loadstring(game:GetService("ServerStorage").DevTools.FreshRequire.Source)().new()
local LS = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.LobbyScreen
local HudPolished = Fresh:Require(LS.HudPolished)
local HudCorner = Fresh:Require(LS.HudCorner)
local UiFx = Fresh:Require(game.StarterPlayer.StarterPlayerScripts.Client.UI.UiFx) -- the copy the binder uses (hover / press in previews)

local gui = StarterGui.UI.LobbyScreen:Clone()
gui.Name = "_SizePreview"
gui.Archivable = false
gui.Enabled = true
gui.DisplayOrder = 100
local scaler = gui:FindFirstChild("Scaler")
if scaler then
	scaler:Destroy()
end
gui:SetAttribute("ForceDevice", "PC")
gui.Parent = StarterGui
local screen = gui.Screen
local now = 1000
local actions = {
	Open = function() end,
	Deploy = function() end,
	Settings = function() end,
	Soon = function() end,
	Vote = function() end,
	Has = function() return true end,
	Focus = function() return false end,
	SpawnAction = function() return "Matchmaking" end,
}
local binder = HudPolished.new(gui, actions, nil, { Clock = function() return now end, Players = false, CornerModule = HudCorner })
local function run(seconds)
	local frames = math.max(1, math.ceil(seconds * 60))
	for _ = 1, frames do
		now += seconds / frames
		binder:Step(now)
	end
end
binder:SetSpawn("Ready", true, "Press F")
binder:SetCurrency(143879, 0)
binder:SetRoster({
	{ Key = "1", Name = "InkDasher", Wins = 50 },
	{ Key = "2", Name = "SquidKid_7", Wins = 31 },
	{ Key = "3", Name = "Liam", Wins = 20, You = true },
	{ Key = "4", Name = "TurfLord", Wins = 9 },
	{ Key = "5", Name = "Flyguyayden0608", Wins = 3 },
})
run(3)

local P = {}
function P.Set(o)
	o = o or {}
	for k, v in (o.Attrs or {}) do
		gui:SetAttribute(k, v)
	end
	local z = o.Zoom or 1
	screen.AnchorPoint = Vector2.new(0.5, 0.5)
	screen.Size = UDim2.fromScale(z, z)
	local ax, ay = o.FocusX or 1, o.FocusY or 0 -- the screen point that stays put (1, 0 = the top-right corner)
	screen.Position = UDim2.fromScale(ax + (0.5 - ax) * z, ay + (0.5 - ay) * z)
	task.wait()
	binder:Refit(nil)
	run(o.Run or 1)
	task.wait()
	return tostring(screen.AbsoluteSize)
end
function P.Run(s)
	run(s)
end
function P.Hot(name, hot)
	local handle = UiFx.Get(screen.Hotbar.Categories[name .. "Btn"])
	handle.StateChanged:Fire(if hot then "Hot" else "Idle")
end
function P.Binder()
	return binder
end
function P.Close()
	pcall(function()
		binder:Destroy()
	end)
	gui:Destroy()
	_G.SizePreview = nil
end
_G.SizePreview = P
return "preview up: view " .. tostring(screen.AbsoluteSize) .. " camera " .. tostring(workspace.CurrentCamera.ViewportSize)
