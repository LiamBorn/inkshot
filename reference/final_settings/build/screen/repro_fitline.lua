-- Live-like Edit check for the 2026-11-02 touch header bug (fs-screen): the screen clone gets UiScale.Attach the way
-- UiScreens binds it, renders in a non-Archivable StarterGui folder, goes board -> Touch (tablet, phone) -> board,
-- and reports the header / version / tab label boxes after UiScale's deferred FitLine has run.
-- Paste into execute_luau (Edit). Leaves nothing behind.
local StarterGui = game:GetService("StarterGui")
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local loader = F.new()
local Controllers = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
local M = Controllers.UIController.Menus
local SettingsFinal = loader:Require(M.Screens.SettingsFinal)
local ScreenCloner = loader:Require(Controllers.UiScreens.ScreenCloner)
local UiScale = loader:Require(game.StarterPlayer.StarterPlayerScripts.Client.UI.UiScale)
local Signal = loader:Require(game.ReplicatedStorage.Shared.Utilities.Signal)
local SettingsBinding = loader:Require(M.Model.SettingsBinding)
local SettingsSchema = loader:Require(Controllers.SettingsController.SettingsSchema)
local values = SettingsSchema.defaults()
local source = { Changed = Signal.new() }
function source.GetValue(_, key) return values[key] end
function source.Set(_, key, value)
	local okS, clean = SettingsSchema.sanitizeValue(key, value)
	if okS and values[key] ~= clean then values[key] = clean; source.Changed:Fire(key, clean) end
end
local device = { "KeyboardMouse" }
local app = {
	Settings = SettingsBinding.new(source), DeviceChanged = Signal.new(),
	GetDevice = function() return device[1] end, GetPadStyle = function() return "Xbox" end,
	Back = function() end, Toast = function() end, Cue = function() end, Studio = true,
}
local old = StarterGui:FindFirstChild("FinalSettingsRepro")
if old then old:Destroy() end
local folder = Instance.new("Folder")
folder.Name = "FinalSettingsRepro"
folder.Archivable = false
folder.Parent = StarterGui
local gui = ScreenCloner.CloneScreen(game.StarterGui.UI.SettingsScreen, nil, 57)
gui.Parent = folder
gui.Enabled = true
local attachment = UiScale.Attach(gui) -- as UiScreens' bindScreen does, before the binder
task.wait()
local screen = SettingsFinal.new(app, Instance.new("Frame"), gui, nil)
local bridge = gui.FinalBridge
local out = {}
local function settle()
	for _ = 1, 3 do
		task.wait() -- UiScale's FitLine runs on deferred AbsoluteSize signals
	end
end
local function report(label: string)
	local header = gui.Screen.Board.Header
	local title = header.Title
	local big = title:FindFirstChild("BigText")
	local version = gui.Screen.Board.Footer:FindFirstChild("Version")
	local vbig = version and version:FindFirstChild("BigText")
	local tabLabel = gui.Screen.Board.Rail.TabGeneral.Label
	local tbig = tabLabel:FindFirstChild("BigText")
	table.insert(out, string.format(
		"%-14s title abs=%dx%d pos=%d,%d textSize=%s scaled=%s bigText=%s | version abs=%dx%d bigText=%s | tab label abs=%dx%d bigText=%s",
		label, title.AbsoluteSize.X, title.AbsoluteSize.Y, title.AbsolutePosition.X, title.AbsolutePosition.Y,
		tostring(title.TextSize), tostring(title.TextScaled), big and string.format("%.2f", big.Scale) or "none",
		version and version.AbsoluteSize.X or -1, version and version.AbsoluteSize.Y or -1, vbig and string.format("%.2f", vbig.Scale) or "none",
		tabLabel.AbsoluteSize.X, tabLabel.AbsoluteSize.Y, tbig and string.format("%.2f", tbig.Scale) or "none"))
end
bridge:Invoke("Freeze", 1000)
screen:Show()
bridge:Invoke("At", 3)
attachment:Refresh() -- UiScreens' present() refreshes on every Show
-- each state: the screen renders once, then UiScale's deferred FitLine runs LAST (as live, once the screen is idle)
local function state(label: string)
	bridge:Invoke("Step", 0.1)
	settle()
	report(label)
end
state("board")
device[1] = "Touch"
app.DeviceChanged:Fire()
state("touch (tablet)")
bridge:Invoke("Viewport", Vector2.new(844, 390))
state("touch (phone)")
bridge:Invoke("Viewport", nil)
device[1] = "KeyboardMouse"
app.DeviceChanged:Fire()
state("board again")
screen:Destroy()
attachment:Destroy()
folder:Destroy()
return table.concat(out, "\n")
