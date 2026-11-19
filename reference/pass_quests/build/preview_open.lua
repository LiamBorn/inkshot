-- preview_open.lua (Pass session, 2026-10-19): an Edit-mode look at the Pass screen. A non-Archivable clone of
-- StarterGui.UI.Drafts.PassScreen_V2 goes into StarterGui (drawn in the viewport) as "PassPreview", scaled by the
-- real UiScale / BigText, and the pushed PassController (fresh code) binds it with sample quests, shows it and steps
-- the entrance to rest. Then screen_capture. ALWAYS run preview_close.lua afterwards.
local StarterGui = game:GetService("StarterGui")
local DevTools = game:GetService("ServerStorage").DevTools
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local L = loadstring(DevTools.FreshRequire.Source)().new()
local PassController = L:Require(Client.Controllers.PassController)
local UiScale = L:Require(Client.UI.UiScale)
local BigText = L:Require(Client.UI.BigText)

local NAME = "PassPreview"
local old = StarterGui:FindFirstChild(NAME)
if old ~= nil then
	old:Destroy()
end
local gui = StarterGui.UI.Drafts.PassScreen_V2:Clone()
gui.Name = NAME
gui.Archivable = false
gui.Enabled = true
local scaler = gui:FindFirstChild("Scaler")
if scaler ~= nil then
	scaler:Destroy() -- (LocalScripts never run in Edit; gone anyway, as in UiScreens' clones)
end
gui.Parent = StarterGui
task.wait(0.1)
UiScale.Attach(gui)
pcall(BigText.Bind, gui)

local now, server = 0, 1760000000
local view = {
	Enabled = true,
	Week = 2900,
	ResetsAt = server + 3 * 86400 + 7 * 3600 + 12 * 60 + 30,
	Slots = {
		{ Text = "Play 5 rounds", Target = 5, Progress = 2, Reward = { Kind = "Coins", Amount = 250 } },
		{ Text = "Get 10 head-hit splats", Target = 10, Progress = 4, Reward = { Kind = "Coins", Amount = 500 } },
		{ Text = "Win 3 Team Deathmatch rounds", Target = 3, Progress = 3, Done = true, Reward = { Kind = "Coins", Amount = 1000 } },
	},
}
PassController:Stop()
PassController:UseEnv({
	Clock = function()
		return now
	end,
	ServerNow = function()
		return server
	end,
	Quests = function()
		return view
	end,
	Lobby = function()
		return { Back = function() return true end }
	end,
	Revealed = function()
		return true
	end,
	Country = function()
		return "US"
	end,
	Ping = function()
		return 31
	end,
	PlaceVersion = function()
		return game.PlaceVersion
	end,
	RegisterDefault = function()
		return true
	end,
	Reduced = function()
		return false
	end,
})
PassController:Bind(gui)
PassController:SetShown(true)
local stopAt = if select("#", ...) > 0 then tonumber((...)) else nil -- optional: stop the entrance this many s in
local frames = if stopAt ~= nil then math.round(stopAt * 60) else 120
for _ = 1, frames do
	now += 1 / 60
	server += 1 / 60
	PassController:Step(1 / 60)
end
local s = PassController:Inspect()
return string.format(
	"preview %s at %s: Entrance=%s Version=%q rows=%d Warnings=%d",
	gui:GetFullName(),
	tostring(gui.AbsoluteSize),
	s.Entrance,
	s.Version,
	#((s.Panel or {}).Rows or {}),
	s.Warnings
)
