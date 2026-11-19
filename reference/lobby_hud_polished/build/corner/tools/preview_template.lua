-- lhp-corner visual preview (Edit): a non-Archivable, script-free copy of Drafts.LobbyScreen_Polished in StarterGui
-- named _lhp_corner_preview, its HudCorner stepped on its own clock. _G.LhpCornerPreview.Set(state) moves it to a state
-- ("rest", "hover", "open", "soon", "tucked", "ui12"); _G.LhpCornerPreview.Close() removes everything.
local StarterGui = game:GetService("StarterGui")
local DevTools = game:GetService("ServerStorage").DevTools
if _G.LhpCornerPreview then
	pcall(_G.LhpCornerPreview.Close)
end
local F = loadstring(DevTools.FreshRequire.Source)().new()
local HudCorner = F:Require(game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.LobbyScreen.HudCorner)
local template = StarterGui.UI.Drafts.LobbyScreen_Polished
local gui = template:Clone()
for _, d in gui:GetDescendants() do
	if d:IsA("LuaSourceContainer") then
		d:Destroy()
	end
end
gui.Name = "_lhp_corner_preview"
gui.Archivable = false
gui.DisplayOrder = 95
local screen = gui.Screen
-- only the corner shows
for _, part in screen:GetChildren() do
	if part:IsA("GuiObject") and part.Name ~= "Status" and part.Name ~= "Players" and part.Name ~= "TopBar" then
		part.Visible = false
	end
end
gui.Enabled = true
gui.Parent = StarterGui
task.wait()
local corner = HudCorner.new(screen, { Players = false, Actions = { Settings = function() end } })
local view = screen.AbsoluteSize
local function layout(uiScale)
	corner:Layout({ Device = "PC", ViewSize = view, Unit = view.Y / 1080, Safe = 0, Factor = 1, UiScale = uiScale })
end
layout(1)
corner:SetRoster({
	{ Key = "1", Name = "InkDasher", Wins = 14 },
	{ Key = "2", Name = "SquidKid_7", Wins = 12 },
	{ Key = "3", Name = "LiamBorn", Wins = 10, You = true },
	{ Key = "4", Name = "TurfLord", Wins = 9 },
	{ Key = "5", Name = "SplatQueen", Wins = 8 },
	{ Key = "6", Name = "NeonNarwhal", Wins = 7 },
})
corner:SetStats({ PingMs = 62, Fps = 60, Region = "United States", Version = 41 })
local t = 0
local function run(seconds)
	for _ = 1, math.max(1, math.ceil(seconds * 60)) do
		t += 1 / 60
		corner:Step(t, 1 / 60)
	end
end
run(0.3)
local P = {}
function P.Set(state)
	if state == "rest" then
		corner:_hover(nil)
		run(0.5)
	elseif state == "hover" then
		corner:_hover("Settings")
		run(0.4)
	elseif state == "open" then
		if not corner:Inspect().TopBar.Open then
			corner:_press("Settings")
		end
		run(0.4)
		corner:_hover("DailyRewards")
		run(0.4)
	elseif state == "soon" then
		corner:_hover("Codes")
		run(0.2)
		corner:_press("Codes")
		run(0.12)
	elseif state == "tucked" then
		corner:_hover(nil)
		run(0.4)
		corner:_toggle()
		run(0.6)
	elseif state == "ui12" then
		for _, name in { "Status", "Players", "TopBar" } do
			local s = Instance.new("UIScale")
			s.Name = "SettingsUiScale"
			s.Scale = 1.2
			s.Parent = screen[name]
		end
		layout(1.2)
		run(0.1)
	end
	task.wait()
	local i = corner:Inspect()
	local pill = screen.TopBar.Pill
	return string.format("%s: open=%s tip=%s '%s' drop=%.1f out=%.2f | pill abs %s size %s | status right %.1f", state, tostring(i.TopBar.Open), tostring(i.TopBar.Tip.Key), tostring(i.TopBar.Tip.Text), i.Players.Drop, i.Players.Out, tostring(pill.AbsolutePosition), tostring(pill.AbsoluteSize), i.Status.RightPx)
end
function P.Close()
	corner:Destroy()
	gui:Destroy()
	_G.LhpCornerPreview = nil
end
P.Corner = corner
_G.LhpCornerPreview = P
return "preview up: view " .. tostring(view) .. " | " .. P.Set("rest")
