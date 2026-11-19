-- Edit-mode smoke test of Menus.Screens.SettingsInkShot on a script-free copy of the InkShot template (nothing shown).
-- Run: loadstring(HttpService:GetAsync("http://127.0.0.1:8851/smoke.lua"))()
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local fr = F.new()
local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Menus = Controllers.UIController.Menus
local Signal = fr:Require(ReplicatedStorage.Shared.Utilities.Signal)
local ScreenCloner = fr:Require(Controllers.UiScreens.ScreenCloner)
local SettingsBinding = fr:Require(Menus.Model.SettingsBinding)
local SettingsSchema = fr:Require(Controllers.SettingsController.SettingsSchema)
local SettingsInkShot = fr:Require(Menus.Screens.SettingsInkShot)

local templateName = ...
local authored = StarterGui.UI:FindFirstChild("SettingsScreen")
if authored == nil or authored:GetAttribute("Design") ~= "InkShot" then
	authored = StarterGui.UI.Drafts:FindFirstChild(templateName or "SettingsScreen_InkShot")
end
local log = {}
local function say(...)
	local parts = {}
	for i = 1, select("#", ...) do
		table.insert(parts, tostring(select(i, ...)))
	end
	table.insert(log, table.concat(parts, " "))
end
local fails = 0
local function check(cond, what)
	if not cond then
		fails += 1
		say("FAIL", what)
	end
end

local values = SettingsSchema.defaults()
local source = { Changed = Signal.new(), Values = values }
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
local backs, toasts = 0, {}
local app = {
	Settings = SettingsBinding.new(source),
	DeviceChanged = Signal.new(),
	GetDevice = function()
		return "KeyboardMouse"
	end,
	GetPadStyle = function()
		return "Xbox"
	end,
	Back = function()
		backs += 1
	end,
	Toast = function(text)
		table.insert(toasts, text)
	end,
	Cue = function() end,
	Studio = true,
}
local gui = ScreenCloner.CloneScreen(authored, nil, 57)
local canvas = Instance.new("Frame")
local ok, screen = pcall(SettingsInkShot.new, app, canvas, gui, nil)
check(ok, "bind: " .. tostring(screen))
if not ok then
	gui:Destroy()
	return table.concat(log, "\n")
end
local t0 = os.clock()
local function at(dt)
	screen:_render(t0 + dt)
end
-- show (no UiScreens: the panel opens at once) and let the dropdown finish
screen:Show()
screen._openAt = t0
screen._buildAt = t0 + 0.14
at(1.2)
local state = gui.InkShotBridge:Invoke("State")
say("GENERAL rows:", #state.Rows, table.concat(state.Rows, ","))
say("keybinds:", state.KeyBinds, "crosshair preview module:", state.CrosshairPreview, "info:", state.Info)
check(#state.Rows >= 18, "GENERAL lists its rows")
check(state.Info == "CAMERA SENSITIVITY", "info panel shows the first row")
-- slider: drag fraction
local v = gui.InkShotBridge:Invoke("Fraction", "FieldOfView", 1)
check(v == 100, "FOV slider to max = 100 (got " .. tostring(v) .. ")")
at(1.6)
-- toggle: Third Person OFF (= First)
gui.InkShotBridge:Invoke("Pick", "CameraView", "First")
check(values.CameraView == "First", "Camera view OFF picks first person")
gui.InkShotBridge:Invoke("Pick", "ToggleAim", true)
check(values.ToggleAim == true, "Toggle Aim ON")
at(1.8)
-- reset the info row (focus FOV first)
gui.InkShotBridge:Invoke("Focus", "FieldOfView")
gui.InkShotBridge:Invoke("Press", "Reset")
check(values.FieldOfView == 82, "RESET puts FOV back to 82 (got " .. tostring(values.FieldOfView) .. ")")
-- reset all: first press arms, second resets
gui.InkShotBridge:Invoke("Press", "ResetAll")
check(gui.InkShotBridge:Invoke("State").Armed == true, "RESET ALL arms first")
gui.InkShotBridge:Invoke("Press", "ResetAll")
task.wait(1)
check(values.CameraView == "Third" and values.ToggleAim == false, "RESET ALL restores the tab")
check(#toasts == 1, "RESET ALL toasts once")
-- tabs
for index, expect in { [2] = "CrosshairDot", [3] = nil, [4] = nil } do
	gui.InkShotBridge:Invoke("Tab", index)
	at(3 + index)
	at(3 + index + 0.2)
	at(3 + index + 0.9)
	local s = gui.InkShotBridge:Invoke("State")
	say("tab", index, "rows", #s.Rows, s.Rows[2], "info", s.Info, "content", math.floor(s.Content))
	check(s.Tab == index, "tab " .. index .. " selected")
	if expect then
		check(table.find(s.Rows, expect) ~= nil, "tab " .. index .. " lists " .. expect)
	end
end
-- crosshair value
gui.InkShotBridge:Invoke("Tab", 2)
at(9)
at(9.5)
local w = gui.InkShotBridge:Invoke("Fraction", "CrosshairLength", 0.5)
check(w == 15, "crosshair length half = 15 (got " .. tostring(w) .. ")")
-- anchors: every GuiObject of the bound screen
local bad = {}
for _, d in gui:GetDescendants() do
	if d:IsA("GuiObject") and (d.AnchorPoint.X ~= 0.5 or d.AnchorPoint.Y ~= 0.5) then
		table.insert(bad, d:GetFullName())
	end
end
say("anchors not 0.5,0.5:", #bad, bad[1] or "")
check(#bad == 0, "every part anchored at 0.5, 0.5")
-- close
screen:Hide()
at(20)
task.wait(0.4)
say("phase after close:", screen._phase, "backs", backs)
screen:Destroy()
app.Settings:Destroy()
gui:Destroy()
canvas:Destroy()
say(fails == 0 and "SMOKE PASSED" or ("SMOKE FAILED: " .. fails))
return table.concat(log, "\n")
