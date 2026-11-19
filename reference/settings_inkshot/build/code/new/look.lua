-- Edit-mode look: binds SettingsInkShot to an unsaved copy of the template in StarterGui and poses it at time `dt`
-- after opening, on tab `tab`. Returns the copy's name; destroy it after the capture (look.lua "clean").
local args = { ... }
local tab, dt, extra = tonumber(args[1]) or 1, tonumber(args[2]) or 1.5, args[3]
local StarterGui = game:GetService("StarterGui")
for _, old in StarterGui:GetChildren() do
	if old.Name == "InkShotLook" then
		old:Destroy()
	end
end
if tab == 0 then
	return "clean"
end
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local fr = F.new()
local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Menus = Controllers.UIController.Menus
local Signal = fr:Require(ReplicatedStorage.Shared.Utilities.Signal)
local SettingsBinding = fr:Require(Menus.Model.SettingsBinding)
local SettingsSchema = fr:Require(Controllers.SettingsController.SettingsSchema)
local SettingsInkShot = fr:Require(Menus.Screens.SettingsInkShot)
local authored = StarterGui.UI:FindFirstChild("SettingsScreen")
if authored == nil or authored:GetAttribute("Design") ~= "InkShot" then
	authored = StarterGui.UI.Drafts.SettingsScreen_InkShot
end
local values = SettingsSchema.defaults()
local source = { Changed = Signal.new() }
function source.GetValue(_, key)
	return values[key]
end
function source.Set(_, key, value)
	local ok, clean = SettingsSchema.sanitizeValue(key, value)
	if ok and values[key] ~= clean then
		values[key] = clean
		source.Changed:Fire(key, clean)
	end
end
local app = {
	Settings = SettingsBinding.new(source),
	DeviceChanged = Signal.new(),
	GetDevice = function() return "KeyboardMouse" end,
	GetPadStyle = function() return "Xbox" end,
	Back = function() end,
	Toast = function() end,
	Cue = function() end,
	Studio = true,
}
local gui = authored:Clone()
gui.Name = "InkShotLook"
gui.Archivable = false
for _, s in gui:GetDescendants() do
	if s:IsA("LuaSourceContainer") then
		s:Destroy()
	end
end
gui.DisplayOrder = 1000
gui.Enabled = true
gui.Parent = StarterGui
-- the Scaler's text work, roughly: FitLine labels keep TextScaled
local canvas = Instance.new("Frame")
local screen = SettingsInkShot.new(app, canvas, gui, nil)
screen:Show()
local t0 = os.clock()
screen._openAt = t0 - 5
screen._buildAt = t0 - 5
if tab ~= 1 then
	screen:_selectTab(tab)
	screen._tabAt = t0 - 3
	screen._switchAt = t0 - 2.9
end
screen:_render(t0)
screen._switchAt = nil
screen._buildAt = t0 - 2
if extra == "hover" then
	for _, view in screen._views do
		if view.Shown and view.Kind == "Slider" then
			screen._hover = view
			view.HoverK = 1
			screen._focus = view
			screen:_pickInfo(view)
			break
		end
	end
end
screen._infoAt = t0 - 2
screen:_render(t0)
screen:_render(t0 + 0.01)
screen:_stopStepping()
gui:SetAttribute("Stepping", false)
return "posed tab " .. tab
